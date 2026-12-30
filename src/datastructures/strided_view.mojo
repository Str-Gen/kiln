"""Origin-tracked sequences with checked strides in either direction."""

from std.builtin.rebind import downcast
from std.collections import Array, ImmSpan, Span
from std.iter import Iterator, Iterable, IterableOwned, StopIteration
from std.math import iota


enum ViewError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid view construction or access. No change to source data."""

    case invalid_step
    case invalid_start
    case index_out_of_bounds
    case step_overflow
    case index_overflow
    case size_overflow
    case length_mismatch
    case invalid_width


@fieldwise_init
struct _Steps[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Copyable, Movable
):
    var data: Span[Self.T, Self.origin]
    var position: Int
    var step: Int
    var remaining: Int

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.origin):
        return (self.remaining, {self.remaining})

    def __next__(
        mut self,
    ) raises StopIteration -> ref[Self.origin] Self.T __accesses(
        none Self.origin
    ):
        if self.remaining == 0:
            raise StopIteration()
        var i = self.position
        self.remaining -= 1
        if self.remaining:
            self.position += self.step
        return self.data[i]


@fieldwise_init
struct _CopySteps[mut: Bool, //, T: Copyable, origin: Origin[mut=mut]](
    Copyable, Iterator, Movable
):
    # Trait calls can materialize owned values, direct loops borrow.
    comptime Element = Self.T
    var steps: _Steps[Self.T, Self.origin]

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.origin):
        return self.steps.bounds()

    def __next__(
        mut self,
    ) raises StopIteration -> ref[Self.origin] Self.T __accesses(
        none Self.origin
    ):
        return self.steps.__next__()


struct StridedView[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Copyable,
    Iterable where conforms_to(T, Copyable),
    IterableOwned where conforms_to(T, Copyable),
    Movable,
    ReversibleRange where conforms_to(T, Copyable),
    Sized,
):
    """Borrow start, start+step, ... of a contiguous span.

    Copies share the backing cells and retain the same origin. End all
    views, references and iterators before moving or resizing the owner.
    Construction, copying, indexing, composition and iterator steps use
    O(1) time and space, excluding any element copies through Iterator.
    """

    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = _CopySteps[downcast[Self.T, Copyable], Self.origin]
    comptime IteratorOwnedType: Iterator = _CopySteps[
        downcast[Self.T, Copyable], Self.origin
    ]

    comptime ReversedType: Iterator = Self.IteratorOwnedType

    var _data: Span[Self.T, Self.origin]
    var _start: Int
    var _step: Int
    var _count: Int

    def __init__(
        out self, data: Span[Self.T, Self.origin], step: Int, *, start: Int = 0
    ) raises ViewError:
        """Require step > 0 and 0 <= start <= len(data). End means empty."""
        if step <= 0:
            raise ViewError.invalid_step
        if start < 0 or start > len(data):
            raise ViewError.invalid_start
        self._data = data
        self._start = start
        self._step = step
        var n = len(data) - start
        self._count = 0 if n == 0 else 1 + (n - 1) // step

    def __len__(self) -> Int __accesses(none Self.origin):
        """Return the number of logical elements, including zero."""
        return self._count

    def step(self) -> Int __accesses(none Self.origin):
        """Return signed spacing in source cells. Negative means descending."""
        return self._step

    def offset(
        self, i: Int
    ) raises ViewError -> Int __accesses(none Self.origin):
        """Return an index in the original span. Require 0 <= i < len(self)."""
        if i < 0 or i >= self._count:
            raise ViewError.index_out_of_bounds
        return self._start + i * self._step

    def __getitem__(
        self, i: Int
    ) raises ViewError -> ref[Self.origin] Self.T __accesses(none Self.origin):
        """Borrow a cell under offset's checks, writable for a mutable source.
        """
        return self._data[self.offset(i)]

    def every(self, step: Int, *, start: Int = 0) raises ViewError -> Self:
        """Compose with a positive step in logical coordinates.

        Require 0 <= start <= len(self) and representable combined step
        even for empty and singleton views. End always gives an empty view.
        """
        if step <= 0:
            raise ViewError.invalid_step
        if start < 0 or start > self._count:
            raise ViewError.invalid_start
        if step > Int.max // abs(self._step):
            raise ViewError.step_overflow
        var result = self.copy()
        result._step *= step
        var n = self._count - start
        result._count = 0 if n == 0 else 1 + (n - 1) // step
        if n:
            result._start += start * self._step
        return result^

    def reversed(self) -> Self:
        """Borrow in reverse order in O(1), retaining the source mutability.

        Empty stays empty. Exclude Int.min as a step in both directions
        so even an empty or singleton view can always reverse again.
        """
        var result = self.copy()
        if self._count:
            result._start += (self._count - 1) * self._step
        result._step = -self._step
        return result^

    def __reversed__(
        self,
    ) -> Self.ReversedType where conforms_to(Self.T, Copyable):
        """Return the standard reverse iterator for copyable elements."""
        return self.reversed().__iter__()

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        """Borrow in increasing logical order. Empty stops immediately."""
        return {{self._data, self._start, self._step, self._count}}

    def __iter__(
        ref self,
    ) -> _Steps[Self.T, Self.origin] where not conforms_to(Self.T, Copyable):
        """Expose move-only records by reference in direct for loops."""
        return {self._data, self._start, self._step, self._count}

    def __iter__(
        var self,
    ) -> Self.IteratorOwnedType where conforms_to(Self.T, Copyable):
        """Consume the view while retaining a borrow of the backing span."""
        return {{self._data, self._start, self._step, self._count}}


def _even_lanes[width: Int]() -> Array[SIMDLength, width]:
    var mask = Array[SIMDLength, width](fill=0)
    for i in range(width):
        mask[i] = 2 * i
    return mask^


@inline(.always)
def _read_group[
    dtype: DType, //, width: Int
](data: ImmSpan[Scalar[dtype], _], base: Int, step: Int) -> SIMD[dtype, width]:
    # Internal precondition: base and the next width-1 positions
    # at signed spacing step all belong to data.
    var p = data.unsafe_ptr()
    if step == 1:
        # SAFETY: the complete group is contiguous and live.
        return p.unsafe_load[width=width](base)
    if step == -1:
        # SAFETY: base is the last required cell in this contiguous range.
        return p.unsafe_load[width=width](base - (width - 1)).reversed()
    var low = base - 2 * (width - 1) if step == -2 else base
    if abs(step) == 2 and low <= len(data) - 2 * width:
        # SAFETY: the last unused odd cell must be part of the span,
        # too. Fall through to an exact gather at the physical edge.
        var left = p.unsafe_load[width=width](low)
        var right = p.unsafe_load[width=width](low + width)
        var evens = left.shuffle[mask=_even_lanes[width]()](right)
        return evens if step > 0 else evens.reversed()
    # SAFETY: these are exactly the prevalidated logical positions.
    var offsets = iota[.int, width](Int(0)) * step + base
    return p.unsafe_gather[width=width](offsets)


@fieldwise_init
struct _LaneInput[dtype: DType, origin: ImmOrigin](ImplicitlyCopyable):
    # A validated, read-only logical sequence.
    var data: ImmSpan[Scalar[Self.dtype], Self.origin]
    var start: Int
    var step: Int
    var count: Int

    @inline(.always)
    def read[width: Int](self, i: Int) -> SIMD[Self.dtype, width]:
        # Internal precondition: [i,i+width) is inside [0,count).
        var base = self.start + i * self.step
        comptime if width == 1:
            return self.data[base]
        else:
            return _read_group[width](self.data, base, self.step)


def _lane_input[
    dtype: DType, o: ImmOrigin
](data: ImmSpan[Scalar[dtype], o]) -> _LaneInput[dtype, o]:
    return {data, 0, 1, len(data)}


def _lane_input[
    dtype: DType, o: Origin
](view: StridedView[Scalar[dtype], o]) -> _LaneInput[dtype, ImmOrigin(o)]:
    return {view._data.as_imm(), view._start, view._step, view._count}


@inline(.always)
def _copy_steps[
    dtype: DType, //, width: Int
](
    data: ImmSpan[Scalar[dtype], _],
    base: Int,
    step: Int,
    count: Int,
    dst: MutPointer[Scalar[dtype], _],
    written: Int,
):
    # Caller guarantees count live source positions and count writable
    # fresh slots at written. No pointer past the last logical element
    # is formed, even at step == Int.max.
    var i = 0
    comptime if width > 1:
        while i <= count - width:
            var x = _read_group[width](data, base + i * step, step)
            # SAFETY: a full group fits the uninitialized suffix.
            dst.unsafe_store[width=width](written + i, x)
            i += width
    while i < count:
        # SAFETY: i is a live logical index and a fresh output slot.
        dst.unsafe_store(written + i, data[base + i * step])
        i += 1


def pack_strided[
    dtype: DType, //, width: Int = 1
](view: StridedView[Scalar[dtype], _]) -> List[Scalar[dtype]] __accesses(
    imm view.origin
):
    """Copy the view into a fresh contiguous list, preserving source and order.

    Width 1, 2, 4, 8 or 16. Empty returns an empty list. O(1+n) time
    and owned output, O(width) temporary values.
    """
    comptime assert width in (1, 2, 4, 8, 16), "invalid stride width"
    var n = view._count
    # SAFETY: n is bounded by the backing span. Each slot is initialized
    # exactly once by a full store or a scalar copy, with no early exit.
    var result = List[Scalar[dtype]](unsafe_uninit_length=n)
    _copy_steps[width](
        view._data.as_imm(), view._start, view._step, n, result.unsafe_ptr(), 0
    )
    return result^
