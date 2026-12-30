"""Deterministic sampling and stable bucket distribution."""

from std.bit import pop_count
from std.collections import ImmSpan, MutSpan
from std.sys import simd_width_of
from ._lane_mask import _lane_mask
from .bounds import _bound_index
from .permutation import _apply_destinations


enum SampleSortError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid sampling parameters or unordered explicit boundaries."""

    case invalid_size
    case unordered_cuts


struct SampleSplitters[
    T: Comparable & Copyable & Deinitable, *, descending: Bool = False
](Copyable, Movable):
    """Owned ordered boundaries. Copies take O(b) work and space for b
    buckets. Moving takes O(1). Require a strict weak ordering for T.
    """

    var _cuts: List[Self.T]

    @staticmethod
    @inline(.always)
    def _before(a: Self.T, b: Self.T) -> Bool:
        comptime if Self.descending:
            return b < a
        else:
            return a < b

    def __init__(
        out self,
        values: ImmSpan[Self.T, _],
        buckets: Int,
        *,
        oversample: Int = 8,
    ) raises SampleSortError:
        """Choose cuts at regular sample quantiles without changing values.

        Require positive parameters. Use b = min(buckets, n), at least
        one even when empty. One bucket uses no cuts. Otherwise take m =
        min(n, b*oversample) spaced samples. O(1+m log(m+1)) work and
        O(m) temporary space plus the b-1 owned cuts.
        """
        if buckets < 1 or oversample < 1:
            raise SampleSortError.invalid_size
        var n = len(values)
        var b = max(1, min(n, buckets))
        self._cuts = List[Self.T](capacity=b - 1)
        if b == 1:
            return

        # No overflow even if both caller-supplied sizes equal Int.max.
        var m = n if oversample > n // b else b * oversample
        var sample = List[Self.T](capacity=m)
        for j in range(m):
            # floor((2j+1)n/(2m)) with a single widened product.
            var index = Int(
                (Int128(j) * Int128(n) + Int128(n // 2)) // Int128(m)
            )
            sample.append(values[index].copy())
        sort[stable=True](sample, Self._before)
        for i in range(1, b):
            var rank = Int((Int128(i) * Int128(m) - 1) // Int128(b))
            self._cuts.append(sample[rank].copy())

    def __init__(out self, *, cuts: ImmSpan[Self.T, _]) raises SampleSortError:
        """Copy already ordered cuts in O(1+k) work and space for k cuts.

        Empty creates one bucket. Allow repeats and reject inversions.
        """
        self._cuts = List[Self.T](capacity=len(cuts))
        for i in range(len(cuts)):
            if i and Self._before(cuts[i], cuts[i - 1]):
                raise SampleSortError.unordered_cuts
            self._cuts.append(cuts[i].copy())

    def cuts(self) -> ImmSpan[Self.T, origin_of(self._cuts[0])]:
        """Borrow all cuts until move or drop in O(1). May be empty."""
        return self._cuts

    def bucket_count(self) -> Int:
        """Return one plus the number of cuts in O(1)."""
        return len(self._cuts) + 1

    @inline(.always)
    def bucket(self, value: Self.T) -> Int:
        """Count cuts strictly before value. Equal keys go left.

        O(1+log b) time and O(1) scratch. No cuts gives zero. No changes
        or retained references.
        """
        return _bound_index(self.cuts(), value, Self._before)

    def counts(self, values: ImmSpan[Self.T, _]) -> List[Int]:
        """Borrow n keys and return b counts, all zero for empty input.

        O(b+n(1+log b)) work and O(1) extra space beyond the output.
        """
        var result = List[Int](length=self.bucket_count(), fill=0)
        for value in values:
            result[self.bucket(value)] += 1
        return result^

    def scatter(self, values: MutSpan[Self.T, _]) -> List[Int]:
        """Stably group values in place and return b+1 bucket boundaries.

        All boundaries are zero on empty input. Positions can change.
        O(b+n(1+log b)) work, n temporary indices, no record copies.
        """
        var labels = List[Int](capacity=len(values))
        for i in range(len(values)):
            labels.append(self.bucket(values[i]))
        return _distribute(values, labels^, self.bucket_count())

    def scatter[
        U: Movable
    ](
        self, values: MutSpan[U, _], *, key: Some[def(U) raises -> Self.T]
    ) raises -> List[Int]:
        """Group as above with one key call per record, in input order.

        No calls for empty input. Errors leave positions intact. Supports
        move-only records and adds only the projection costs.
        """
        var labels = List[Int](capacity=len(values))
        for i in range(len(values)):
            labels.append(self.bucket(key(values[i])))
        return _distribute(values, labels^, self.bucket_count())


def _distribute[
    T: Movable
](values: MutSpan[T, _], var labels: List[Int], buckets: Int) -> List[Int]:
    # The spare leading zero lets the same table hold final endpoints.
    var offsets = List[Int](length=buckets + 1, fill=0)
    for label in labels:
        offsets[label + 1] += 1
    var total = 0
    for j in range(1, len(offsets)):
        var count = offsets[j]
        offsets[j] = total
        total += count
    for i in range(len(labels)):
        var j = labels[i] + 1
        labels[i] = offsets[j]
        offsets[j] += 1
    # Each destination belongs to one disjoint bucket and occurs once.
    _apply_destinations(values, labels)
    return offsets^


def bucket_counts_simd[
    d: DType, descending: Bool, //, width: Int = simd_width_of[d]()
](
    plan: SampleSplitters[Scalar[d], descending=descending],
    values: ImmSpan[Scalar[d], _],
) -> List[Int]:
    """Count borrowed numeric keys with the same ordering as plan.counts.

    For at most 16 cuts scan once per cut, with scalar tails and no
    padding. O(b+n(b-1)) lane work and O(width) extra space. Use binary
    counts for width one, shorter inputs and more cuts. No NaNs.
    """
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid bucket width"
    var n = len(values)
    var cuts = plan.cuts()
    if width == 1 or n < width or len(cuts) > 16:
        return plan.counts(values)
    var result = List[Int](capacity=plan.bucket_count())
    var remaining = n
    for cut in cuts:
        # Count a nested suffix of the key order. No conflicting writes.
        var after = 0
        var i = 0
        while n - i >= width:
            # SAFETY: only complete groups with scalar alignment.
            var group = values.unsafe_ptr().unsafe_load[width=width](i)
            comptime if descending:
                after += Int(pop_count(_lane_mask(group.lt(cut))))
            else:
                after += Int(pop_count(_lane_mask(group.gt(cut))))
            i += width
        while i < n:
            after += Int(plan._before(cut, values[i]))
            i += 1
        result.append(remaining - after)
        remaining = after
    result.append(remaining)
    return result^
