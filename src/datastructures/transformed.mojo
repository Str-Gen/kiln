"""On-demand transforms with scalar callbacks or pure SIMD policies."""

from std.collections import ImmSpan
from std.iter import Iterable, IterableOwned, Iterator, StopIteration
from std.sys import size_of
from .strided_view import StridedView, ViewError, _LaneInput, _lane_input


@fieldwise_init
struct _Transformed[
    Source: Iterator,
    Result: Movable,
    Function: def(var Source.Element) -> Result,
](IterableOwned, Iterator, Movable):
    comptime Element = Self.Result
    comptime IteratorOwnedType = Self

    var _source: Self.Source
    var _function: Self.Function
    var _done: Bool

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._done:
            return 0, {0}
        return self._source.bounds()

    def __next__(mut self) raises StopIteration -> Self.Element:
        if self._done:
            raise StopIteration()
        try:
            return self._function(next(self._source))
        except StopIteration:
            self._done = True
            raise


def transformed[
    T: Copyable & Deinitable, Result: Movable, //, F: def(var T) -> Result
](source: List[T], var function: F) -> _Transformed[
    type_of(ImmSpan(source)).IteratorOwnedType, Result, F
]:
    """Borrow a list's elements with the same semantics as a span transform.

    Retain the element-storage origin so a move or structural edit
    to the list invalidates the iterator.
    """
    return {iter(ImmSpan(source)), function^, False}


def transformed[
    origin: ImmOrigin,
    U: Iterable,
    Result: Movable,
    //,
    F: def(var U.IteratorType[origin].Element) -> Result,
](ref[origin] source: U, var function: F) -> _Transformed[
    U.IteratorType[origin], Result, F
]:
    """Borrow source and own the captured transform as a single-pass iterator.

    Make the source iterator now. Transform each requested element
    exactly once in order and transfer the result, even if move-only.
    The first exhaustion is permanent. Empty never invokes function.
    Keep the source and captured origins live throughout iteration.
    The adapter allocates nothing and uses O(1) space and O(1) work
    per pull, excluding source, element and callback operations.
    """
    return {iter(source), function^, False}


def transformed[
    U: IterableOwned,
    Result: Movable,
    //,
    F: def(var U.IteratorOwnedType.Element) -> Result,
](var source: U, var function: F) -> _Transformed[
    U.IteratorOwnedType, Result, F
]:
    """Consume source with the same order, exhaustion and costs.

    Pass owned inputs, including move-only records, to the transform.
    Early destruction drops the rest without transforming it.
    """
    return {iter(source^), function^, False}


trait LaneTransform:
    """Pure, independent conversion of scalar values to another numeric type.

    At each supported width including one, each output lane must equal
    applying the width-one operation to its input, in O(width) work.
    """

    comptime Input: DType
    comptime Output: DType

    def apply[w: Int](self, x: SIMD[Self.Input, w]) -> SIMD[Self.Output, w]:
        ...


trait _LaneKernel:
    comptime Output: DType

    def run[w: Int](self, i: Int) -> SIMD[Self.Output, w]:
        ...


@fieldwise_init
struct _Unary[P: LaneTransform & Movable & Deinitable, origin: ImmOrigin](
    Movable, _LaneKernel
):
    comptime Output = Self.P.Output
    var input: _LaneInput[Self.P.Input, Self.origin]
    var op: Self.P

    @inline(.always)
    def run[w: Int](self, i: Int) -> SIMD[Self.Output, w]:
        return self.op.apply[w](self.input.read[w](i))


struct _LaneMap[width: Int, K: _LaneKernel & Movable & Deinitable](
    IterableOwned, Iterator, Movable, Sized
):
    """Single-pass results, with an optional bulk drain."""

    comptime Element = Scalar[Self.K.Output]
    comptime IteratorOwnedType = Self

    var _kernel: Self.K
    var _n: Int
    var _end: Int
    var _i: Int
    var _buffer: SIMD[Self.K.Output, Self.width]

    def __init__(out self, var kernel: Self.K, n: Int):
        comptime assert Self.width in (
            1,
            2,
            4,
            8,
            16,
            32,
            64,
        ), "invalid transform width"
        self._kernel = kernel^
        self._n = n
        self._end = n - n % Self.width
        self._i = 0
        self._buffer = SIMD[Self.K.Output, Self.width](0)

    def __iter__(var self) -> Self:
        return self^

    def __len__(self) -> Int:
        """Return the number still available in O(1)."""
        return self._n - self._i

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        return len(self), {len(self)}

    @inline(.always)
    def __next__(mut self) raises StopIteration -> Self.Element:
        var i = self._i
        if i == self._n:
            raise StopIteration()
        self._i += 1
        comptime if Self.width > 1:
            if i < self._end:
                var lane = i % Self.width
                if lane == 0:
                    self._buffer = self._kernel.run[Self.width](i)
                return self._buffer[lane]
        return self._kernel.run[1](i)

    def collect(mut self) raises ViewError -> List[Self.Element]:
        """Drain all r remaining results to a fresh list in O(1+r) time.

        Preserve unread buffered lanes and evaluate each further group
        once. Exhausted gives an empty list. Reject an unrepresentable
        output size before advancing. O(r) output and O(width) scratch.
        """
        comptime w = Self.width
        var n = len(self)
        if n > Int.max // size_of[Self.Element]():
            raise ViewError.size_overflow
        # SAFETY: the three loops initialize the disjoint logical
        # ranges [start,first group), complete groups and scalar tail.
        var out_values = List[Self.Element](unsafe_uninit_length=n)
        var dst = out_values.unsafe_ptr()
        var start = self._i
        comptime if w > 1:
            while self._i < self._end and self._i % w:
                # SAFETY: nonzero lane of the current live group.
                dst.unsafe_store(self._i - start, self._buffer[self._i % w])
                self._i += 1
            while self._i < self._end:
                # SAFETY: this full group fits both input and output.
                dst.unsafe_store[width=w](
                    self._i - start, self._kernel.run[w](self._i)
                )
                self._i += w
        while self._i < self._n:
            # SAFETY: one live scalar input and a fresh output slot.
            dst.unsafe_store(self._i - start, self._kernel.run[1](self._i))
            self._i += 1
        return out_values^


def transform_lanes[
    dtype: DType,
    P: LaneTransform & Movable & Deinitable,
    o: ImmOrigin,
    //,
    width: Int = 1,
](data: ImmSpan[Scalar[dtype], o], var op: P) -> _LaneMap[width, _Unary[P, o]]:
    """Borrow a scalar span and own a pure transform, in increasing order.

    Width 1, 2, 4, 8, 16, 32 or 64. Evaluate groups on demand and
    retain at most width-1 future results. Use scalar lanes for the tail.
    No heap allocation by the iterator. O(width) state and worst-case
    pull work, O(1+n) total work. Empty never runs op. Use collect()
    to drain into an owned list. Keep the source stable while borrowed.
    """
    comptime assert dtype == P.Input, "transform input dtype must match"
    var source = rebind[_LaneInput[P.Input, o]](_lane_input(data))
    return {{source, op^}, len(data)}


def transform_lanes[
    dtype: DType,
    P: LaneTransform & Movable & Deinitable,
    o: Origin,
    //,
    width: Int = 1,
](view: StridedView[Scalar[dtype], o], var op: P) -> _LaneMap[
    width, _Unary[P, ImmOrigin(o)]
]:
    """Borrow a strided source with transform_lanes costs and logical order."""
    comptime assert dtype == P.Input, "transform input dtype must match"
    var source = rebind[_LaneInput[P.Input, ImmOrigin(o)]](_lane_input(view))
    return {{source, op^}, len(view)}
