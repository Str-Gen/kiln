"""Online trailing windows. See docs/rolling.md."""

from std.collections import Deque
from std.sys import size_of
from std.os import abort
from .order_statistic_tree import OrderStatisticTree
from .hash_map import HashMap


union WindowError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid window, exhausted sample index or late event."""

    case invalid_width()
    case index_overflow()
    case invalid_duration()
    case late_event()


@fieldwise_init
struct WindowPoint[T: Copyable & Deinitable](Copyable, Movable):
    """Owned value and zero-based stream index. Uses element copy semantics."""

    var index: Int
    var value: Self.T


@fieldwise_init
struct WindowExtrema[T: Copyable & Deinitable](Copyable, Movable):
    """Independent earliest minimum and maximum in the current window."""

    var low: WindowPoint[Self.T]
    var high: WindowPoint[Self.T]


struct SlidingExtrema[T: Copyable & Deinitable & Comparable](Movable, Sized):
    """Maintain extrema of the last width samples including short prefixes.

    Require a stable strict weak order under <. Assume constant-cost values.
    Keep no borrows. O(width) storage, O(1) moves.
    """

    var _low: Deque[WindowPoint[Self.T]]
    var _high: Deque[WindowPoint[Self.T]]
    var _width: Int
    var _at: Int

    def __init__(out self, width: Int) raises WindowError:
        """Begin empty. Require positive width. O(1) initial allocation."""
        if width <= 0:
            raise WindowError.invalid_width()
        self._width = width
        self._at = 0
        self._low = Deque[WindowPoint[Self.T]](shrink=False)
        self._high = Deque[WindowPoint[Self.T]](shrink=False)

    def __len__(self) -> Int:
        """Count samples in the current window, O(1)."""
        return min(self._at, self._width)

    def reset(mut self):
        """Clear all candidates and restart indices at zero, O(1+width)."""
        self._low.clear()
        self._high.clear()
        self._at = 0

    def push(mut self, value: Self.T) raises -> WindowExtrema[Self.T]:
        """Append one sample and copy both earliest extrema, even on first push.

        O(1) amortized, O(width) worst-case. Reject a sample after Int.max
        pushes before changing state. Preserve all earlier returned values.
        """
        if self._at == Int.max:
            raise WindowError.index_overflow()
        var expired = self._at - self._width
        if self._low and self._low[0].index <= expired:
            _ = self._low.popleft()
        if self._high and self._high[0].index <= expired:
            _ = self._high.popleft()
        while self._low and value < self._low[len(self._low) - 1].value:
            _ = self._low.pop()
        while self._high and self._high[len(self._high) - 1].value < value:
            _ = self._high.pop()
        self._low.append(WindowPoint[Self.T](self._at, value.copy()))
        self._high.append(WindowPoint[Self.T](self._at, value.copy()))
        self._at += 1
        return WindowExtrema[Self.T](self._low[0].copy(), self._high[0].copy())


@fieldwise_init
struct WindowMedian[T: Copyable & Deinitable](Copyable, Movable):
    """Owned central values. Equal for odd length, no rounding for even."""

    var lower: Self.T
    var upper: Self.T


@fieldwise_init
struct _Occurrence[T: Copyable & Deinitable & Comparable](
    Comparable, Copyable, Movable
):
    var value: Self.T
    var slot: Int

    def __lt__(self, other: Self) -> Bool:
        if self.value < other.value:
            return True
        if other.value < self.value:
            return False
        return self.slot < other.slot

    def __eq__(self, other: Self) -> Bool:
        return self.slot == other.slot and self.value == other.value


struct SlidingMedian[T: Copyable & Deinitable & Comparable](Movable, Sized):
    """Exact middle pair for each trailing prefix, with duplicate expiration.

    Require stable strict weak order under < and constant-cost key operations.
    O(width) owned values and nodes, O(1) moves. No borrows retained.
    """

    var _values: List[Self.T]
    var _tree: OrderStatisticTree[_Occurrence[Self.T]]
    var _width: Int
    var _slot: Int

    def __init__(out self, width: Int) raises WindowError:
        """Reserve a representable ring of positive width and start empty."""
        if width <= 0 or width > Int.max // size_of[_Occurrence[Self.T]]():
            raise WindowError.invalid_width()
        self._width = width
        self._slot = 0
        self._tree = OrderStatisticTree[_Occurrence[Self.T]]()
        self._values = List[Self.T](capacity=width)

    def __len__(self) -> Int:
        """Current sample count in O(1)."""
        return len(self._values)

    def reset(mut self):
        """Clear all occurrences in O(1+width) and retain ring storage."""
        self._tree.clear()
        self._values.clear()
        self._slot = 0

    def push(mut self, value: Self.T) raises -> WindowMedian[Self.T]:
        """Append, expire the oldest if full and copy both central values.

        The first push yields the input twice. Worst-case O(log(width+1))
        work and constant extra space under fixed-size node allocation.
        """
        if len(self._values) == self._width:
            var old = _Occurrence[Self.T](
                self._values[self._slot].copy(), self._slot
            )
            _ = self._tree.remove(old)
            self._values[self._slot] = value.copy()
        else:
            self._values.append(value.copy())
        _ = self._tree.insert(_Occurrence[Self.T](value.copy(), self._slot))
        self._slot += 1
        if self._slot == self._width:
            self._slot = 0
        var n = len(self._values)
        var a = self._tree.select((n - 1) // 2)
        var b = self._tree.select(n // 2)
        return WindowMedian[Self.T](a.value.copy(), b.value.copy())


struct SlidingDistinct[T: Copyable & Deinitable & Hashable & Equatable](
    Movable, Sized
):
    """Count distinct keys in the last width samples including short prefixes.

    Equality implies identical stable hash. Own ring and key copies with
    no escaping borrows. O(width) storage. O(1) moves.
    """

    var _values: List[Self.T]
    var _counts: HashMap[Self.T, Int]
    var _width: Int
    var _slot: Int

    def __init__(out self, width: Int) raises WindowError:
        """Reserve room for width live keys in O(width). Start empty.

        Require a positive width with representable table and ring.
        """
        if width <= 0:
            raise WindowError.invalid_width()
        var counts = HashMap[Self.T, Int]()
        try:
            counts.reserve(width)
        except:
            raise WindowError.invalid_width()
        self._width = width
        self._slot = 0
        self._counts = counts^
        self._values = List[Self.T](capacity=width)

    def capacity(self) -> Int:
        """Reserved hash slots, constant through reuse. O(1)."""
        return self._counts.capacity()

    def __len__(self) -> Int:
        """Number of current observations including repeats, O(1)."""
        return len(self._values)

    def distinct(self) -> Int:
        """Number of positive frequencies, zero if empty. O(1)."""
        return len(self._counts)

    def frequency(self, key: Self.T) -> Int:
        """Return multiplicity or zero. Expected O(1), worst O(width)."""
        return self._counts.get(key).or_else(0)

    def reset(mut self):
        """Clear all observations and retain capacity. O(width)."""
        self._counts.clear()
        self._values.clear()
        self._slot = 0

    def push(mut self, value: Self.T) raises -> Int:
        """Append and return distinct count, one on the first observation.

        Expire before inserting to stay within reserved capacity. Expected
        amortized O(1) under well-distributed hashing, worst O(width²)
        on adversarial tombstone cleanup, excluding variable key costs.
        """
        if len(self._values) == self._width:
            ref old = self._values[self._slot]
            var n = self.frequency(old)
            if n == 1:
                _ = self._counts.remove(old)
            else:
                _ = self._counts.insert(old.copy(), n - 1)
            self._values[self._slot] = value.copy()
        else:
            self._values.append(value.copy())
        var next_count = self.frequency(value) + 1
        _ = self._counts.insert(value.copy(), next_count)
        self._slot += 1
        if self._slot == self._width:
            self._slot = 0
        return self.distinct()


comptime _WideSum = SIMD[DType.int128, 1]


@fieldwise_init
struct _Event(ImplicitlyCopyable):
    var at: Int
    var value: Int


struct TimeWindowSum(Movable, Sized):
    """Sum Int observations on the inclusive interval [now-duration,now].

    Use nondecreasing Int timestamps and retain every live event, including
    ties. All values and sums are owned. Widening to signed 128 bits covers
    every representable deque length and all timestamp differences.
    """

    var _duration: Int
    var _events: Deque[_Event]
    var _latest: Int
    var _sum: _WideSum

    def __init__(out self, duration: Int) raises WindowError:
        """Begin empty in O(1). Reject negative durations."""
        if duration < 0:
            raise WindowError.invalid_duration()
        self._duration = duration
        self._events = Deque[_Event](shrink=False)
        self._latest = Int.min
        self._sum = 0

    def __len__(self) -> Int:
        """Current event count, O(1)."""
        return len(self._events)

    def total(self) -> _WideSum:
        """Exact 128-bit sum in O(1), zero when empty."""
        return self._sum

    def reset(mut self):
        """Clear events and time in O(1+live events). Release grown storage."""
        self._events.clear()
        self._latest = Int.min
        self._sum = 0

    def advance(mut self, now: Int) raises WindowError -> _WideSum:
        """Advance without insertion. Return zero if no events remain.

        Reject a backward move before mutation. O(1+expired) worst-case,
        amortized O(1) over pushes and advances.
        """
        if now < self._latest:
            raise WindowError.late_event()
        self._latest = now
        var first = _WideSum(now) - _WideSum(self._duration)
        while self._events and _WideSum(self._events[0].at) < first:
            try:
                self._sum -= _WideSum(self._events.popleft().value)
            except:
                # The guard checked nonempty and no intervening call mutates it.
                abort("time window lost a live event")
        return self._sum

    def push(mut self, now: Int, value: Int) raises WindowError -> _WideSum:
        """Advance, insert and return the new sum. Equal times are valid.

        Reject late events before any change. Amortized O(1) work, worst
        O(1+peak live count) on growth or bulk expiration. Storage stays
        O(1+peak live count) until reset.
        """
        _ = self.advance(now)
        self._events.append(_Event(now, value))
        self._sum += _WideSum(value)
        return self._sum
