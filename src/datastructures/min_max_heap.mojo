"""Double-ended heap. See docs/blue1/min_max_heap.md."""

from std.bit import bit_width
from .priority_heap import _heap_less


struct MinMaxHeap[
    T: Comparable & Movable & Deinitable,
    less: def(T, T) thin -> Bool = _heap_less[T],
](Movable, Sized):
    """Own values under a strict weak ordering in alternating min and max levels.

    Ties are unstable. Finish top borrows before mutation, moves or destruction.
    O(1+peak length) storage. Count comparisons and moves at unit cost.
    """

    var _data: List[Self.T]

    def __init__(out self):
        """Create an empty heap in O(1)."""
        self._data = List[Self.T]()

    def __init__(out self, var values: List[Self.T]):
        """Take a list and arrange it bottom-up in O(n). Empty is valid."""
        self._data = values^
        for i in range(len(self) // 2 - 1, -1, -1):
            if bit_width(UInt64(i + 1)) % 2:
                self._sink[True](i)
            else:
                self._sink[False](i)

    def __len__(self) -> Int:
        """Return the number of items, counting duplicates, in O(1)."""
        return len(self._data)

    def _wins[low: Bool](self, i: Int, j: Int) -> Bool:
        comptime if low:
            return Self.less(self._data[i], self._data[j])
        else:
            return Self.less(self._data[j], self._data[i])

    def _rise[low: Bool](mut self, var i: Int):
        while i >= 3:
            var g = (i - 3) // 4
            if not self._wins[low](i, g):
                break
            self._data.swap_elements(i, g)
            i = g

    def push(mut self, var value: Self.T):
        """Move in a value. O(log(n+2)) amortized, O(n+1) worst on growth."""
        var i = len(self)
        self._data.append(value^)
        if i == 0:
            return
        var p = (i - 1) // 2
        if bit_width(UInt64(i + 1)) % 2:
            if self._wins[False](i, p):
                self._data.swap_elements(i, p)
                self._rise[False](p)
            else:
                self._rise[True](i)
        else:
            if self._wins[True](i, p):
                self._data.swap_elements(i, p)
                self._rise[True](p)
            else:
                self._rise[False](i)

    def insert(mut self, var value: Self.T):
        """Move in a value, as push does. O(log(n+2)) amortized."""
        self.push(value^)

    def _max_index(self) -> Int:
        if len(self) == 1:
            return 0
        if len(self) > 2 and self._wins[False](2, 1):
            return 2
        return 1

    def peek_min(self) raises -> ref[self._data[0]] Self.T:
        """Borrow a minimum in O(1). Reject empty."""
        if not len(self):
            raise Error("empty min-max heap")
        return self._data[0]

    def peek_max(self) raises -> ref[self._data[0]] Self.T:
        """Borrow a maximum in O(1). Reject empty."""
        if not len(self):
            raise Error("empty min-max heap")
        return self._data[self._max_index()]

    def minimum(self) raises -> ref[self._data[0]] Self.T:
        """Borrow a minimum in O(1), as peek_min does."""
        return self.peek_min()

    def maximum(self) raises -> ref[self._data[0]] Self.T:
        """Borrow a maximum in O(1), as peek_max does."""
        return self.peek_max()

    def _sink[low: Bool](mut self, var i: Int):
        var n = len(self)
        while i < n // 2:
            var best = i
            var child = 2 * i + 1
            for j in range(child, min(n, child + 2)):
                if self._wins[low](j, best):
                    best = j
                if j < n // 2:
                    var first = 2 * j + 1
                    for k in range(first, min(n, first + 2)):
                        if self._wins[low](k, best):
                            best = k
            if best == i:
                break
            self._data.swap_elements(i, best)
            var p = (best - 1) // 2
            if p == i:
                break
            # A two-level move can violate the intervening opposite level.
            if self._wins[low](p, best):
                self._data.swap_elements(p, best)
            i = best

    def _remove[low: Bool](mut self, i: Int) -> Self.T:
        if i == len(self) - 1:
            return self._data.pop()
        self._data.swap_elements(i, len(self) - 1)
        var result = self._data.pop()
        self._sink[low](i)
        return result^

    def pop_min(mut self) raises -> Self.T:
        """Move out a minimum in O(log(n+1)) worst case. Reject empty."""
        if not len(self):
            raise Error("empty min-max heap")
        return self._remove[True](0)

    def pop_max(mut self) raises -> Self.T:
        """Move out a maximum in O(log(n+1)) worst case. Reject empty."""
        if not len(self):
            raise Error("empty min-max heap")
        return self._remove[False](self._max_index())

    def extract_min(mut self) raises -> Self.T:
        """Move out a minimum, as pop_min does. O(log(n+1))."""
        return self.pop_min()

    def extract_max(mut self) raises -> Self.T:
        """Move out a maximum, as pop_max does. O(log(n+1))."""
        return self.pop_max()
