"""Checked frequency counts. See docs/blue1/frequency_fenwick.md."""

from .fenwick_tree import FenwickTree


struct FrequencyFenwick(Copyable, Movable, Sized):
    """Own nonnegative Int64 bins with exact Int64 total.

    Storage and independent copies take O(n+1). All failures leave
    counts unchanged. Queries return scalars, never borrows.
    """

    var _counts: FenwickTree[DType.int64]
    var _total: Int64

    def __init__(out self, count: Int = 0) raises:
        """Create count zeros in O(n+1). Reject invalid storage sizes."""
        self._counts = FenwickTree[DType.int64](count)
        self._total = 0

    def __init__(out self, values: List[Int64]) raises:
        """Copy live values in O(n+1). Reject negatives or a total above Int64.max.
        """
        var total = Int64(0)
        for x in values:
            if x < 0 or x > Int64.max - total:
                raise Error("invalid frequency or overflowing total")
            total += x
        self._counts = FenwickTree[DType.int64](values)
        self._total = total

    def __len__(self) -> Int:
        """Number of bins in O(1), including zero-frequency bins."""
        return len(self._counts)

    def total(self) -> Int64:
        """Number of occurrences in O(1), zero when empty."""
        return self._total

    def prefix_sum(self, end: Int) raises -> Int64:
        """Count [0,end) in O(log(n+1)). Require 0 <= end <= n."""
        return self._counts.prefix_sum(end)

    def get(self, i: Int) raises -> Int64:
        """Read bin i in O(log(n+1)). Require 0 <= i < n."""
        return self._counts.get(i)

    def add(mut self, i: Int, delta: Int64) raises:
        """Add at i in O(log(n+1)). Require a valid bin, result and total."""
        var old = self.get(i)
        if delta < -old or delta > Int64.max - self._total:
            raise Error("negative frequency or overflowing total")
        self._counts.add(i, delta)
        self._total += delta

    def set(mut self, i: Int, value: Int64) raises:
        """Replace bin i in O(log(n+1)). Reject invalid bin, value or total."""
        if value < 0:
            raise Error("negative frequency")
        self.add(i, value - self.get(i))

    def select(self, k: Int64) raises -> Int:
        """Find the bin of occurrence k (zero-based) in O(log(n+1)).

        Negative ranks raise. Missing gives n, including zero on empty.
        Use O(1) scratch with no allocation or mutation.
        """
        if k < 0:
            raise Error("negative occurrence rank")
        var n = len(self)
        if k >= self._total:
            return n
        var step = 1
        while step <= n // 2:
            step *= 2
        var end = 0
        var left = k
        while step:
            # end is divisible by 2*step, so the proposed block
            # (one-based endpoint end+step) starts exactly at end.
            var nxt = end + step
            if nxt <= n:
                var count = self._counts._tree[nxt - 1]
                if count <= left:
                    end = nxt
                    left -= count
            step //= 2
        return end
