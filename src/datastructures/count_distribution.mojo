"""Integer support, generalized inverses and batches of count distributions."""

from std.collections import ImmSpan
from std.sys import size_of
from ._probability import _load_tail
from .continuous_distribution import (
    DistributionError,
    _law_width,
    _probabilities,
)


def _counts[w: Int](xs: ImmSpan[Int, _], i: Int) -> SIMD[.int64, w]:
    var k = SIMD[.int64, w](Int64(xs[i]))
    for j in range(1, min(w, len(xs) - i)):
        k[j] = Int64(xs[i + j])
    return k


trait CountDistribution:
    """An integer law with nonnegative support and two directly evaluated tails.

    Implement the inclusive support, masses and paired tails for every Int.
    The two kernels must be pure and independent by lane at widths 1, 2, 4,
    and 8. Batches repeat a valid input to fill their final group.
    All returned lists own their contents. No method retains a borrow.
    """

    def support(self) -> Tuple[Int, Optional[Int]]:
        """First and last supported values. Use None for unbounded support."""
        ...

    def mass_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> SIMD[.float64, w]:
        """Return P(X=k) per lane, zero outside the support."""
        ...

    def tail_lanes[
        w: Int
    ](self, k: SIMD[.int64, w]) raises DistributionError -> Tuple[
        SIMD[.float64, w], SIMD[.float64, w]
    ]:
        """Return ordered P(X<=k), P(X>k) pairs per lane."""
        ...

    def pmf(self, k: Int) raises DistributionError -> Float64:
        """Probability of exactly k in one mass query."""
        return self.mass_lanes[1](Int64(k))

    def tails(self, k: Int) raises DistributionError -> Tuple[Float64, Float64]:
        """Return inclusive lower and strict upper probability in one query."""
        return self.tail_lanes[1](Int64(k))

    def cdf(self, k: Int) raises DistributionError -> Float64:
        """Return P(X<=k) in one tail query."""
        return self.tails(k)[0]

    def survival(self, k: Int) raises DistributionError -> Float64:
        """Return P(X>k) in one tail query."""
        return self.tails(k)[1]

    def _inverse[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.int64, w]:
        _probabilities[w](p)
        return self._search[w, upper](p)

    def _search[
        w: Int, upper: Bool
    ](self, p: SIMD[.float64, w]) raises DistributionError -> SIMD[.int64, w]:
        comptime K = SIMD[.int64, w]
        var (first, last) = self.support()
        var end = p.eq(0) if upper else p.eq(1)
        var low = K(Int64(first))
        var high = low
        if last:
            high = K(Int64(last.value()))
            low = end.select(high, low)
        else:
            if end.reduce_or():
                raise DistributionError.result_too_large
            # Find an upper bracket with saturating doubling plus one.
            var limit = K(Int64(Int.max))
            while True:
                var (a, b) = self.tail_lanes[w](high)
                var more = b.gt(p) if upper else a.lt(p)
                if not more.reduce_or():
                    break
                if (more & high.eq(limit)).reduce_or():
                    raise DistributionError.result_too_large
                low = more.select(high, low) + more.cast[.int64]()
                var next = min(high, K(Int64(Int.max // 2))) * 2 + 1
                high = more.select(next, high)
        while low.lt(high).reduce_or():
            var mid = low + ((high - low) >> 1)
            var (a, b) = self.tail_lanes[w](mid)
            var move = (b.gt(p) if upper else a.lt(p)) & low.lt(high)
            low = move.select(mid, low) + move.cast[.int64]()
            high = move.select(high, mid)
        return low

    def quantile(self, p: Float64) raises DistributionError -> Int:
        """First k with CDF >= p inside (0,1). At 0 and 1 return support limits.

        Require a finite probability. Infinite or out-of-Int results raise
        result_too_large. Use O(log(2+last)) tail evaluations for bounded
        support or O(log(2+answer)) for unbounded support and O(1) space.
        """
        return Int(self._inverse[1, False](p))

    def inverse_survival(self, p: Float64) raises DistributionError -> Int:
        """First k with survivor <= p. Reverse the quantile endpoint limits.

        Use the same checks and bounds as quantile. Do not subtract p from one.
        """
        return Int(self._inverse[1, True](p))

    def pmf_many[
        width: Int = 1
    ](self, k: ImmSpan[Int, _]) raises DistributionError -> List[Float64]:
        """Own n masses with O(n+1) extra work beyond grouped mass calls."""
        _law_width[width]()
        var out_values = List[Float64](capacity=len(k))
        for i in range(0, len(k), width):
            var y = self.mass_lanes[width](_counts[width](k, i))
            for j in range(min(width, len(k) - i)):
                out_values.append(y[j])
        return out_values^

    def tails_many[
        width: Int = 1
    ](self, k: ImmSpan[Int, _]) raises DistributionError -> List[
        Tuple[Float64, Float64]
    ]:
        """Check storage and own n tail pairs with O(n+1) grouping work."""
        _law_width[width]()
        comptime Pair = Tuple[Float64, Float64]
        if len(k) > Int.max // size_of[Pair]():
            raise DistributionError.result_too_large
        var output = List[Pair](capacity=len(k))
        for i in range(0, len(k), width):
            var (a, b) = self.tail_lanes[width](_counts[width](k, i))
            for j in range(min(width, len(k) - i)):
                output.append((a[j], b[j]))
        return output^

    def quantile_many[
        width: Int = 1, upper: Bool = False
    ](self, p: ImmSpan[Float64, _]) raises DistributionError -> List[Int]:
        """Own n lower or upper integer inverses, checking probabilities per group.

        Grouping costs O(n+1) beyond searches, bounded by the longest
        search per group. No partial result on failure.
        """
        _law_width[width]()
        var output = List[Int](capacity=len(p))
        for i in range(0, len(p), width):
            var y = self._inverse[width, upper](_load_tail[width](p, i))
            for j in range(min(width, len(p) - i)):
                output.append(Int(y[j]))
        return output^
