"""Axes that extend without reclassifying old bins. See docs/growing-histograms.md."""

from std.collections import Dict, ImmSpan
from std.math import abs, floor, isfinite
from std.sys import size_of
from .binning_axis import BinningAxis
from .histogram_nd import HistogramError, HistogramAccumulator, CountBins


@fieldwise_init
struct AxisGrowth(ImplicitlyCopyable):
    """New bin index and signed change. Positive prepends, negative appends."""

    var index: Int
    var shift: Int


trait GrowingAxis(BinningAxis):
    """Stable extension at one end at a time with no separate flow cells.

    For a known coordinate, update must preserve the layout. A missing
    coordinate must land in a new bin. All old bins retain their meaning
    and move right by max(shift,0). Copies are independent.
    """

    def update(
        mut self, x: Self.Coordinate, limit: Int
    ) raises HistogramError -> AxisGrowth:
        """Extend to contain x, rejecting size above limit without mutation."""
        ...


struct GrowingIntegerAxis(GrowingAxis, ImplicitlyCopyable):
    """Extend a half-open interval of Int keys. O(1) time and space."""

    comptime Coordinate = Int
    comptime ordered = True
    var _low: Int
    var _high: Int

    def __init__(out self, low: Int, high: Int) raises HistogramError:
        """Start at [low,high). Reject nonpositive or unrepresentable size."""
        if low >= high or Int128(high) - Int128(low) > Int128(Int.max):
            raise HistogramError.invalid_axis
        self._low = low
        self._high = high

    def has_underflow(self) -> Bool:
        """No underflow cell. O(1)."""
        return False

    def has_overflow(self) -> Bool:
        """No overflow cell. O(1)."""
        return False

    def __len__(self) -> Int:
        """Current number of bins."""
        return self._high - self._low

    def low(self) -> Int:
        """Lowest included key."""
        return self._low

    def high(self) -> Int:
        """Exclusive upper bound."""
        return self._high

    def index(self, x: Int) -> Int:
        """Without growth, classify below as -1 and above as len(self)."""
        if x < self._low:
            return -1
        if x >= self._high:
            return len(self)
        return x - self._low

    def update(
        mut self, x: Int, limit: Int = Int.max
    ) raises HistogramError -> AxisGrowth:
        """Include x using the fewest new bins and return the new index and shift.

        Raise storage_bounds if the new extent exceeds limit or its
        exclusive upper endpoint would overflow. No change on failure.
        """
        if x == Int.max:
            raise HistogramError.storage_bounds
        var low = min(self._low, x)
        var high = max(self._high, x + 1)
        if Int128(high) - Int128(low) > Int128(limit):
            raise HistogramError.storage_bounds
        var shift = (self._low - low) - (high - self._high)
        self._low = low
        self._high = high
        return AxisGrowth(x - low, shift)


struct GrowingRegularAxis(GrowingAxis, ImplicitlyCopyable):
    """Fixed-origin, half-open binary64 bins. O(1) space.

    Edges are rounded once from origin + k*step. See
    docs/growing-histograms.md for the representable grid.
    """

    comptime Coordinate = Float64
    comptime ordered = True
    comptime _bound = 1 << 51
    var _origin: Float64
    var _width: Float64
    var _first: Int
    var _stop: Int

    def __init__(
        out self, origin: Float64, step: Float64, bins: Int
    ) raises HistogramError:
        """Start with 1..2^51 bins from origin with finite positive step.

        Require finite endpoints and |origin| <= 2^49 step. Raise
        invalid_axis on failure. O(1) time.
        """
        if (
            bins < 1
            or bins > Self._bound
            or not isfinite(origin)
            or not isfinite(step)
            or step <= 0
            or abs(origin) > Float64(1 << 49) * step
            or not isfinite(Float64(bins).fma(step, origin))
        ):
            raise HistogramError.invalid_axis
        self._origin = origin
        self._width = step
        self._first = 0
        self._stop = bins

    def has_underflow(self) -> Bool:
        """No underflow cell. O(1)."""
        return False

    def has_overflow(self) -> Bool:
        """No overflow cell. O(1)."""
        return False

    def __len__(self) -> Int:
        """Current number of bins in O(1)."""
        return self._stop - self._first

    def step(self) -> Float64:
        """Nominal distance between consecutive edges, in O(1)."""
        return self._width

    def _boundary(self, k: Int) -> Float64:
        return Float64(k).fma(self._width, self._origin)

    def edge(self, i: Int) raises HistogramError -> Float64:
        """Read edge i in O(1). Reject i outside [0,B] with invalid_index."""
        if i < 0 or i > len(self):
            raise HistogramError.invalid_index
        return self._boundary(self._first + i)

    def _locate(self, x: Float64, var lo: Int, var hi: Int) -> Int:
        # Keep boundary(lo) <= x < boundary(hi). A rounded quotient
        # only suggests a bin. Check both edges before accepting it.
        var q = (x - self._origin) / self._width
        if Float64(lo) <= q < Float64(hi):
            var k = Int(floor(q))
            if self._boundary(k) <= x < self._boundary(k + 1):
                return k
        while hi - lo > 1:
            var m = lo + (hi - lo) // 2
            if x < self._boundary(m):
                hi = m
            else:
                lo = m
        return lo

    def index(self, x: Float64) -> Int:
        """Classify without growth. Return -1 below, B above or for NaN.

        O(log(1+B)) worst case, at most 52 bisections.
        """
        if x < self._boundary(self._first):
            return -1
        if not x < self._boundary(self._stop):
            return len(self)
        return self._locate(x, self._first, self._stop) - self._first

    def update(
        mut self, x: Float64, limit: Int = Int.max
    ) raises HistogramError -> AxisGrowth:
        """Admit finite x or raise invalid_axis. At most 52 bisections.

        Keep all grid indices within ±2^51, finite endpoints and length
        <= limit. Raise storage_bounds otherwise. No change on error.
        """
        if not isfinite(x):
            raise HistogramError.invalid_axis
        if x < self._boundary(-Self._bound) or x >= self._boundary(Self._bound):
            raise HistogramError.storage_bounds
        var k = self._locate(x, -Self._bound, Self._bound)
        var lo = min(self._first, k)
        var hi = max(self._stop, k + 1)
        if hi - lo > limit or not (
            isfinite(self._boundary(lo)) and isfinite(self._boundary(hi))
        ):
            raise HistogramError.storage_bounds
        var shift = (self._first - lo) - (hi - self._stop)
        self._first = lo
        self._stop = hi
        return AxisGrowth(k - lo, shift)


struct GrowingCategoryAxis[K: Copyable & Deinitable & Hashable & Equatable](
    GrowingAxis
):
    """Own distinct keys in order of first insertion.

    Require stable equality, equal hashes for equal keys and independent
    copies. O(B) storage plus key data. Costs assume unit key operations.
    """

    comptime Coordinate = Self.K
    comptime ordered = False
    # The pinned Dict stores insertion-order slots in Int32 and grows
    # its power-of-two table above 7/8 occupancy.
    comptime _max_labels = 7 * (1 << 28)
    var _labels: List[Self.K]
    var _ids: Dict[Self.K, Int]

    def __init__(out self):
        """Start empty in O(1)."""
        self._labels = List[Self.K]()
        self._ids = Dict[Self.K, Int]()

    def __init__(out self, labels: ImmSpan[Self.K, _]) raises HistogramError:
        """Copy initial labels or raise invalid_axis on duplicates.

        Empty is valid. Expected O(1+B), worst O(1+B²) with collisions.
        """
        var a = Self()
        for x in labels:
            if a.update(x).shift == 0:
                raise HistogramError.invalid_axis
        self = a^

    def __len__(self) -> Int:
        """Number of registered categories in O(1)."""
        return len(self._labels)

    def has_underflow(self) -> Bool:
        """Unordered axes have no underflow cell. O(1)."""
        return False

    def has_overflow(self) -> Bool:
        """No overflow cell. O(1)."""
        return False

    def index(self, x: Self.K) -> Int:
        """Return the index or B on a miss. Expected O(1), worst O(1+B)."""
        return self._ids.get(x, len(self))

    def label(self, i: Int) raises HistogramError -> Self.K:
        """Copy the first key for i, rejecting i outside [0,B) with invalid_index.
        """
        if i < 0 or i >= len(self):
            raise HistogramError.invalid_index
        return self._labels[i].copy()

    def update(
        mut self, x: Self.K, limit: Int = Int.max
    ) raises HistogramError -> AxisGrowth:
        """Register x if new. A new key appends and leaves prior indices valid.

        Copy new keys only. Above limit raise storage_bounds without mutation.
        Enforce the pinned table limit of 7 * 2^28 keys. Expected
        amortized O(1) with dispersed hashes, worst O(1+B²) on rehash.
        """
        var n = len(self)
        if limit < n:
            raise HistogramError.storage_bounds
        var i = self.index(x)
        if i < n:
            return AxisGrowth(i, 0)
        if n == limit or n == Self._max_labels:
            raise HistogramError.storage_bounds
        self._ids[x.copy()] = n
        self._labels.append(x.copy())
        return AxisGrowth(n, -1)


@fieldwise_init
struct BatchGrowth(ImplicitlyCopyable):
    """Number of cells added at each end. Rebase old indices by prepended."""

    var prepended: Int
    var appended: Int


def _integer_bounds[w: Int](xs: ImmSpan[Int, _]) -> Tuple[Int, Int]:
    # At least w input values. All vector loads are full groups.
    var p = xs.unsafe_ptr()
    var lo = p.unsafe_load[width=w](0)
    var hi = lo
    var i = w
    while len(xs) - i >= w:
        var x = p.unsafe_load[width=w](i)
        lo = min(lo, x)
        hi = max(hi, x)
        i += w
    var a = Int(lo.reduce_min())
    var b = Int(hi.reduce_max())
    while i < len(xs):
        a = min(a, xs[i])
        b = max(b, xs[i])
        i += 1
    return a, b


def _regular_bounds[w: Int](xs: ImmSpan[Float64, _]) -> Tuple[Float64, Float64]:
    # A nonfinite bound makes the caller replay the original stream.
    var p = xs.unsafe_ptr()
    var lo = SIMD[DType.float64, w](xs[0])
    var hi = lo
    var i = 0
    while len(xs) - i >= w:
        var x = p.unsafe_load[width=w](i)
        if not isfinite(x).reduce_and():
            for j in range(w):
                if not isfinite(x[j]):
                    return x[j], x[j]
        lo = min(lo, x)
        hi = max(hi, x)
        i += w
    var a = lo.reduce_min()
    var b = hi.reduce_max()
    while i < len(xs):
        if not isfinite(xs[i]):
            return xs[i], xs[i]
        a = min(a, xs[i])
        b = max(b, xs[i])
        i += 1
    return a, b


def _regular_indices[
    w: Int
](axis: GrowingRegularAxis, x: SIMD[DType.float64, w]) -> SIMD[DType.int, w]:
    # Each finite value is already admitted. Accept a vector estimate
    # only if every candidate lies on the grid and brackets its value.
    comptime V = SIMD[DType.float64, w]
    var o = V(axis._origin)
    var s = V(axis._width)
    var q = floor((x - o) / s)
    var valid = q.ge(Float64(axis._first)) & q.lt(Float64(axis._stop))
    valid &= q.fma(s, o).le(x) & (q + 1).fma(s, o).gt(x)
    if valid.reduce_and():
        return q.cast[DType.int]() - axis._first
    var bins = SIMD[DType.int, w](0)
    for j in range(w):
        bins[j] = axis.index(x[j])
    return bins


struct GrowingHistogram[A: GrowingAxis, P: HistogramAccumulator = CountBins](
    Copyable, Movable, Sized
):
    """One extensible axis with a hard bound and policy-defined cells.

    Own the axis and cells. Copy independently in O(B) plus axis copy
    cost for B bins, assuming constant-cost cell operations.
    """

    var _axis: Self.A
    var _limit: Int
    # Lower extensions are stored backwards. Neither end ever inserts
    # into the other list or shifts a previously occupied logical bin.
    var _lower: List[Self.P.Cell]
    var _upper: List[Self.P.Cell]

    def __init__(out self, var axis: Self.A, limit: Int) raises HistogramError:
        """Take the axis. Initialize B empty cells in O(1+B) work and space.

        Require 0 <= B <= limit and room for geometric list growth.
        Raise storage_bounds otherwise. Allocate only as needed.
        """
        if (
            len(axis) < 0
            or len(axis) > limit
            or limit > Int.max // 2 // max(1, size_of[Self.P.Cell]())
        ):
            raise HistogramError.storage_bounds
        self._lower = List[Self.P.Cell]()
        self._upper = List[Self.P.Cell](length=len(axis), fill=Self.P.empty())
        self._axis = axis^
        self._limit = limit

    def __len__(self) -> Int:
        """Current number of bins in O(1)."""
        return len(self._lower) + len(self._upper)

    def limit(self) -> Int:
        """Maximum number of bins in O(1)."""
        return self._limit

    def axis(self) -> Self.A:
        """Return an independent snapshot at the cost of one axis copy."""
        return self._axis.copy()

    def index(self, x: Self.A.Coordinate) -> Int:
        """Borrow x for one nonmutating axis lookup, returning its sentinel on a miss.
        """
        return self._axis.index(x)

    def _cell(self, i: Int) -> Self.P.Cell:
        var split = len(self._lower)
        if i < split:
            return self._lower[split - 1 - i]
        return self._upper[i - split]

    def _put(mut self, i: Int, value: Self.P.Cell):
        var split = len(self._lower)
        if i < split:
            self._lower[split - 1 - i] = value
        else:
            self._upper[i - split] = value

    def at(self, i: Int) raises HistogramError -> Self.P.Output:
        """Read a result in O(1). Reject indices outside [0,B) with invalid_index.
        """
        if i < 0 or i >= len(self):
            raise HistogramError.invalid_index
        return Self.P.result(self._cell(i))

    def _extend(mut self, shift: Int):
        if shift > 0:
            self._lower.resize(len(self._lower) + shift, Self.P.empty())
        elif shift < 0:
            self._upper.resize(len(self._upper) - shift, Self.P.empty())

    def fill(
        mut self, x: Self.A.Coordinate, amount: Self.P.Input
    ) raises HistogramError -> AxisGrowth:
        """Add one amount and return the current index and signed growth.

        Borrow x. The axis can copy new keys. Even a zero amount registers
        a key. On error preserve all bins. A prepend shifts old indices.
        Beyond axis and policy costs allow amortized O(1+g) for g new
        bins, worst-case O(1+B+g) including possible reallocation.
        """
        var i = self.index(x)
        if 0 <= i < len(self):
            var value = Self.P.add(self._cell(i), amount)
            self._put(i, value)
            return AxisGrowth(i, 0)
        # Finish fallible cell arithmetic before committing axis growth.
        var value = Self.P.add(Self.P.empty(), amount)
        var step = self._axis.update(x, self._limit)
        self._extend(step.shift)
        self._put(step.index, value)
        return step

    def fill(
        mut self, x: Self.A.Coordinate
    ) raises HistogramError -> AxisGrowth:
        """As fill(x,amount), with the policy unit."""
        return self.fill(x, Self.P.unit())

    def _admit(
        self, a: Self.A.Coordinate, b: Self.A.Coordinate
    ) -> Tuple[Self, Optional[BatchGrowth]]:
        # Check the final window before allocating. If either endpoint
        # fails, replay from the original layout for first-error priority.
        var axis = self._axis.copy()
        try:
            var x = axis.update(a, self._limit)
            var y = axis.update(b, self._limit)
            var growth = BatchGrowth(
                max(x.shift, 0) + max(y.shift, 0),
                max(-x.shift, 0) + max(-y.shift, 0),
            )
            var trial = Self(axis^, self._limit)
            # Copy old cells to their final indices. The entire batch can
            # then address one contiguous array, even after prior prepends.
            for j in range(len(self)):
                trial._upper[growth.prepended + j] = self._cell(j)
            return trial^, Optional[BatchGrowth](growth)
        except:
            return self.copy(), Optional[BatchGrowth]()

    def _plan[
        width: Int
    ](self, xs: ImmSpan[Self.A.Coordinate, _]) -> Tuple[
        Self, Optional[BatchGrowth]
    ]:
        if len(xs) >= width:
            comptime if width > 1 and Self.A == GrowingIntegerAxis:
                var keys = rebind[ImmSpan[Int, xs.origin]](xs)
                var a, b = _integer_bounds[width](keys)
                return self._admit(
                    rebind[Self.A.Coordinate](a), rebind[Self.A.Coordinate](b)
                )
            elif width > 1 and Self.A == GrowingRegularAxis:
                var keys = rebind[ImmSpan[Float64, xs.origin]](xs)
                var a, b = _regular_bounds[width](keys)
                return self._admit(
                    rebind[Self.A.Coordinate](a), rebind[Self.A.Coordinate](b)
                )
        return self.copy(), Optional[BatchGrowth]()

    def _known[
        unit: Bool, w: Int
    ](
        mut self,
        bins: SIMD[DType.int, w],
        amounts: ImmSpan[Self.P.Input, _],
        i: Int,
    ) raises HistogramError:
        # Combining equal unit counts is exact. Only CountBins has the
        # monotone overflow property required to do this in one add.
        comptime if unit and Self.P == CountBins:
            if bins.eq(bins[0]).reduce_and():
                var k = Int(bins[0])
                self._upper[k] = Self.P.add(
                    self._upper[k], rebind[Self.P.Input](UInt64(w))
                )
                return
        for j in range(w):
            var k = Int(bins[j])
            comptime if unit:
                self._upper[k] = Self.P.add(self._upper[k], Self.P.unit())
            else:
                self._upper[k] = Self.P.add(self._upper[k], amounts[i + j])

    def _batch[
        width: Int, unit: Bool
    ](
        mut self,
        xs: ImmSpan[Self.A.Coordinate, _],
        amounts: ImmSpan[Self.P.Input, _],
    ) raises HistogramError -> BatchGrowth:
        comptime assert width in (1, 2, 4, 8, 16), "invalid growth width"
        comptime if not unit:
            if len(xs) != len(amounts):
                raise HistogramError.length_mismatch
        if not len(xs):
            return BatchGrowth(0, 0)
        var trial, planned = self._plan[width](xs)
        var i = 0
        if planned:
            comptime if width > 1 and Self.A == GrowingIntegerAxis:
                var keys = rebind[ImmSpan[Int, xs.origin]](xs)
                var low = rebind[GrowingIntegerAxis](trial._axis).low()
                while len(keys) - i >= width:
                    var bins = (
                        keys.unsafe_ptr().unsafe_load[width=width](i) - low
                    )
                    trial._known[unit](bins, amounts, i)
                    i += width
            elif width > 1 and Self.A == GrowingRegularAxis:
                var keys = rebind[ImmSpan[Float64, xs.origin]](xs)
                var axis = rebind[GrowingRegularAxis](trial._axis)
                while len(keys) - i >= width:
                    var x = keys.unsafe_ptr().unsafe_load[width=width](i)
                    trial._known[unit](
                        _regular_indices[width](axis, x), amounts, i
                    )
                    i += width
        while i < len(xs):
            comptime if unit:
                _ = trial.fill(xs[i])
            else:
                _ = trial.fill(xs[i], amounts[i])
            i += 1
        var growth: BatchGrowth
        if planned:
            growth = planned.value()
        else:
            growth = BatchGrowth(
                len(trial._lower) - len(self._lower),
                len(trial._upper) - len(self._upper),
            )
        self = trial^
        return growth

    def fill_all[
        width: Int = 4
    ](
        mut self,
        xs: ImmSpan[Self.A.Coordinate, _],
        amounts: ImmSpan[Self.P.Input, _],
    ) raises HistogramError -> BatchGrowth:
        """Atomically apply paired inputs in order and return both growth counts.

        Borrow equal lengths or raise length_mismatch. Empty is a no-op.
        Width 1, 2, 4 (default), 8 or 16. Use O(1+B+g) scratch and
        O(1+B+g+n) work plus axis copy, lookup and policy costs for B
        old and g new bins and n inputs. No aliases survive.
        """
        return self._batch[width, False](xs, amounts)

    def fill_all[
        width: Int = 4
    ](
        mut self, xs: ImmSpan[Self.A.Coordinate, _]
    ) raises HistogramError -> BatchGrowth:
        """As fill_all(xs,amounts) with one policy unit per input."""
        return self._batch[width, True](
            xs, ImmSpan[Self.P.Input, ImmStaticOrigin]()
        )
