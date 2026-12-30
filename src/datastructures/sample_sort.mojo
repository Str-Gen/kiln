"""Deterministic sampling and stable bucket distribution."""

from std.collections import ImmSpan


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
