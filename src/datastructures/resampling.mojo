"""Streaming samples and statistical resampling. See docs/resampling.md."""

from std.sys import size_of


union ResampleError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid capacity, short stream or bad draw at a zero-based position."""

    case invalid_size()
    case too_short()
    case bad_draw(Int)
    case count_overflow()


struct Reservoir[T: Copyable & Deinitable](Movable, Sized):
    """Single-pass sample without replacement using caller-supplied draws.

    Store at most k independent element copies and no references. O(k)
    space, O(1) moves. Returned samples are in slot order.
    """

    var _items: List[Self.T]
    var _k: Int
    var _seen: Int

    def __init__(out self, k: Int) raises ResampleError:
        """Begin empty. Require a nonnegative representable sample size."""
        if k < 0 or k > Int.max // max(1, size_of[Self.T]()):
            raise ResampleError.invalid_size()
        self._items = List[Self.T](capacity=k)
        self._k = k
        self._seen = 0

    def __len__(self) -> Int:
        """Occupied slots in O(1)."""
        return len(self._items)

    def seen(self) -> Int:
        """Number of accepted observations since reset or take, O(1)."""
        return self._seen

    def reset(mut self):
        """Destroy occupied samples and restart in O(1+occupied slots)."""
        self._items.clear()
        self._seen = 0

    def push(
        mut self, value: Self.T, draw: Some[def(Int) -> Int]
    ) raises ResampleError:
        """Consider one value in O(1) plus a draw and at most one copy.

        For positive k after the first k observations, require one independent
        uniform index in [0,bound), where bound is the new stream length.
        Invalid draws preserve state but cannot roll back the draw source.
        Reject exceeding Int.max observations before calling draw.
        """
        if self._seen == Int.max:
            raise ResampleError.count_overflow()
        if self._seen < self._k:
            self._items.append(value.copy())
        elif self._k:
            var i = draw(self._seen + 1)
            if i < 0 or i > self._seen:
                raise ResampleError.bad_draw(self._seen)
            if i < self._k:
                self._items[i] = value.copy()
        self._seen += 1

    def take(mut self) raises ResampleError -> List[Self.T]:
        """Transfer all k values and reserve fresh storage for reuse.

        Fail unchanged if fewer than k observations arrived. Zero k always
        succeeds. O(1) element work and O(k) new reserved storage.
        """
        if self._seen < self._k:
            raise ResampleError.too_short()
        var sample = List[Self.T](capacity=self._k)
        swap(sample, self._items)
        self._seen = 0
        return sample^
