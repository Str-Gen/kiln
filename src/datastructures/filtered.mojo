"""On-demand selection for callbacks and pure, lane-independent predicates."""

from std.bit import count_trailing_zeros, pop_count
from std.collections import Array, ImmSpan
from std.builtin.globals import global_constant
from std.memory import bitcast
from std.iter import Iterable, IterableOwned, Iterator, StopIteration
from std.sys import CompilationTarget, compressed_store, size_of
from .stable_partition import LanePredicate
from .strided_view import StridedView, _LaneInput, _lane_input
from ._lane_mask import _lane_mask


@fieldwise_init
struct _Filtered[Source: Iterator, Predicate: def(Source.Element) -> Bool](
    IterableOwned, Iterator, Movable
) where conforms_to(Source.Element, Deinitable):
    comptime Element = Self.Source.Element
    comptime IteratorOwnedType = Self

    var _source: Self.Source
    var _predicate: Self.Predicate
    var _done: Bool

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._done:
            return 0, {0}
        return 0, self._source.bounds()[1]

    def __next__(mut self) raises StopIteration -> Self.Element:
        if self._done:
            raise StopIteration()
        try:
            while True:
                var item = next(self._source)
                if self._predicate(item):
                    return item^
        except StopIteration:
            self._done = True
            raise


def filtered[
    T: Copyable & Deinitable, //, P: def(T) -> Bool
](source: List[T], var predicate: P) -> _Filtered[
    type_of(ImmSpan(source)).IteratorOwnedType, P
]:
    """Borrow a list's elements with the same semantics as filtered on a span.

    Retain the element-storage origin so a move or a structural edit
    to the list invalidates the iterator.
    """
    return {iter(ImmSpan(source)), predicate^, False}


def filtered[
    origin: ImmOrigin,
    U: Iterable,
    //,
    P: def(U.IteratorType[origin].Element) -> Bool,
](ref[origin] source: U, var predicate: P) -> _Filtered[
    U.IteratorType[origin], P
] where conforms_to(U.IteratorType[origin].Element, Deinitable):
    """Borrow source and own the captured predicate in a single-pass filter.

    Construct the source iterator now. Pull and test in order only on
    demand, exactly once per examined element, dropping rejected values.
    Stop permanently at the first exhaustion, including on empty input.
    Retain the source borrow and captured origins until the iterator dies.
    No allocation by the adapter. O(1) extra storage and O(1+k) work for
    a pull examining k items, excluding source, element and callback work.
    """
    return {iter(source), predicate^, False}


def filtered[
    U: IterableOwned,
    //,
    P: def(U.IteratorOwnedType.Element) -> Bool,
](var source: U, var predicate: P) -> _Filtered[
    U.IteratorOwnedType, P
] where conforms_to(U.IteratorOwnedType.Element, Deinitable):
    """Consume source with the same order, exhaustion and costs.

    Transfer accepted values, including move-only records. Dropping
    early destroys the remaining iterator without calling the predicate.
    """
    return {iter(source^), predicate^, False}


def _byte_order() -> Array[SIMD[.uint8, 8], 256]:
    # The first popcount(mask) lanes list the selected positions in
    # ascending order. Every padding index is valid too.
    var table = Array[SIMD[.uint8, 8], 256](fill=SIMD[.uint8, 8](0))
    for mask in range(256):
        var n = 0
        for bit in range(8):
            if mask & (1 << bit):
                table[mask][n] = UInt8(bit)
                n += 1
    return table^


@inline(.always)
def _pack_bytes[
    d: DType, //, w: Int
](mut values: List[Scalar[d]], used: Int, x: SIMD[d, w], keep: SIMD[.bool, w]):
    comptime assert d in (DType.uint8, DType.int8) and w >= 16
    comptime t = _byte_order()
    ref order = global_constant[t]()
    var mask = _lane_mask[w](keep)
    var dst = values.unsafe_ptr()
    var offset = used
    comptime for j in range(w // 16):
        var a = Int((mask >> UInt64(16 * j)) & 255)
        var b = Int((mask >> UInt64(16 * j + 8)) & 255)
        var lanes = order[a].join(order[b] + 8)
        var block = bitcast[.uint8](x.slice[16, offset=16 * j]())
        var packed = bitcast[d](block._dynamic_shuffle(lanes))
        # SAFETY: Each half writes eight live slots. Prior halves
        # retained at most eight each, so offset + 8 <= used + w.
        # Overwrite only padding, then discard any remaining padding.
        dst.unsafe_store[width=8](offset, packed.slice[8]())
        offset += Int(pop_count(UInt(a)))
        dst.unsafe_store[width=8](offset, packed.slice[8, offset=8]())
        offset += Int(pop_count(UInt(b)))
    values.shrink(offset)


trait _GroupPredicate:
    comptime dtype: DType
    comptime pass_first: Bool

    def mask[
        w: Int
    ](
        self, source: _LaneInput[Self.dtype, _], i: Int, x: SIMD[Self.dtype, w]
    ) -> SIMD[.bool, w]:
        ...


@fieldwise_init
struct _Single[P: LanePredicate & Movable & Deinitable](
    Movable, _GroupPredicate
):
    comptime dtype = Self.P.dtype
    comptime pass_first = False
    var predicate: Self.P

    @inline(.always)
    def mask[
        w: Int
    ](
        self, source: _LaneInput[Self.dtype, _], i: Int, x: SIMD[Self.dtype, w]
    ) -> SIMD[.bool, w]:
        return self.predicate.matches[w](x)


@fieldwise_init
struct _LaneFilter[
    width: Int, P: _GroupPredicate & Movable & Deinitable, origin: ImmOrigin
](IterableOwned, Iterator, Movable):
    comptime Element = Scalar[Self.P.dtype]
    comptime IteratorOwnedType = Self

    var _source: _LaneInput[Self.P.dtype, Self.origin]
    var _predicate: Self.P
    var _cursor: Int
    var _mask: UInt64

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        var ready = Int(pop_count(self._mask))
        var remaining = self._source.count - self._cursor
        var upper = ready + remaining
        comptime if Self.P.pass_first:
            ready += Int(self._cursor == 0 and remaining > 0)
        return ready, {upper}

    @inline(.always)
    def __next__(mut self) raises StopIteration -> Self.Element:
        comptime w = Self.width
        comptime if Self.P.pass_first:
            if self._cursor == 0 and self._source.count:
                self._cursor = 1
                return self._source.read[1](0)
        comptime if w > 1:
            while self._mask == 0 and self._cursor <= self._source.count - w:
                var group = self._source.read[w](self._cursor)
                self._cursor += w
                self._mask = _lane_mask[w](
                    self._predicate.mask[w](
                        self._source, self._cursor - w, group
                    )
                )
            if self._mask:
                var i = Int(count_trailing_zeros(self._mask))
                self._mask &= self._mask - 1
                return self._source.read[1](self._cursor - w + i)
        while self._cursor < self._source.count:
            var x = self._source.read[1](self._cursor)
            self._cursor += 1
            if self._predicate.mask[1](self._source, self._cursor - 1, x):
                return x
        raise StopIteration()

    def collect(mut self) -> List[Self.Element]:
        """Drain in order, preserving matches buffered by earlier pulls.

        O(1+r) time and at most r output slots for r remaining source
        and buffered positions. No separate heap scratch. An empty
        remainder gives an empty list. The iterator stays exhausted.
        """
        comptime w = Self.width
        var first: Self.Element
        try:
            first = next(self)
        except StopIteration:
            return List[Self.Element]()
        var upper = (
            1 + Int(pop_count(self._mask)) + (self._source.count - self._cursor)
        )
        var values = List[Self.Element](capacity=upper)
        values.append(first)
        while self._mask:
            var i = Int(count_trailing_zeros(self._mask))
            self._mask &= self._mask - 1
            values.append(self._source.read[1](self._cursor - w + i))
        comptime if w > 1:
            while self._cursor <= self._source.count - w:
                var x = self._source.read[w](self._cursor)
                self._cursor += w
                var keep = self._predicate.mask[w](
                    self._source, self._cursor - w, x
                )
                if not keep.reduce_or():
                    continue
                var used = len(values)
                comptime if CompilationTarget.has_avx512f() and size_of[
                    Self.Element
                ]() in (4, 8):
                    var accepted = Int(keep.cast[.int]().reduce_add())
                    # SAFETY: the masked store initializes exactly the new slots.
                    values.resize(unsafe_uninit_length=used + accepted)
                    compressed_store(
                        x, values.unsafe_ptr().unsafe_offset(used), keep
                    )
                else:
                    values.extend(x)
                    if not keep.reduce_and():
                        comptime if w >= 16 and Self.P.dtype in (
                            DType.int8,
                            DType.uint8,
                        ) and (
                            CompilationTarget.has_neon()
                            or CompilationTarget.has_sse4()
                        ):
                            _pack_bytes[w](values, used, x, keep)
                        else:
                            var dst = values.unsafe_ptr()
                            # SAFETY: j earlier lanes contributed at most j
                            # matches, so a speculative store fits in the new
                            # group. The final shrink discards any excess.
                            comptime for j in range(w):
                                dst.unsafe_store(used, x[j])
                                used += Int(keep[j])
                            values.shrink(used)
        while self._cursor < self._source.count:
            var x = self._source.read[1](self._cursor)
            self._cursor += 1
            if self._predicate.mask[1](self._source, self._cursor - 1, x):
                values.append(x)
        return values^


def _lane_filter[
    dtype: DType,
    o: ImmOrigin,
    P: _GroupPredicate & Movable & Deinitable,
    //,
    width: Int,
    omit_first: Bool = False,
](source: _LaneInput[dtype, o], var predicate: P) -> _LaneFilter[width, P, o]:
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid filter width"
    comptime assert (
        P.dtype == dtype
    ), "filter predicate dtype must match the input"
    return {
        rebind[_LaneInput[P.dtype, o]](source),
        predicate^,
        min(1, source.count) if omit_first else 0,
        0,
    }


def filter_lanes[
    dtype: DType,
    origin: ImmOrigin,
    P: LanePredicate & Movable & Deinitable,
    //,
    width: Int = 1,
](data: ImmSpan[Scalar[dtype], origin], var predicate: P) -> _LaneFilter[
    width, _Single[P], origin
]:
    """Borrow unchanged scalar data and own a pure predicate, yielding matches.

    Width 1, 2, 4, 8, 16, 32 or 64. Read groups on demand, retaining
    at most width-1 future matches. Use scalar tests for the short tail.
    No heap allocation by the adapter. O(width) state and O(1+n) total
    work, including lane tests. A single pull may examine all remaining
    input. Empty and exhausted iterators stop immediately.
    """
    return _lane_filter[width](_lane_input(data), _Single[P](predicate^))


def filter_lanes[
    dtype: DType,
    origin: Origin,
    P: LanePredicate & Movable & Deinitable,
    //,
    width: Int = 1,
](view: StridedView[Scalar[dtype], origin], var predicate: P) -> _LaneFilter[
    width, _Single[P], ImmOrigin(origin)
]:
    """Borrow a strided source with filter_lanes costs and logical order."""
    return _lane_filter[width](_lane_input(view), _Single[P](predicate^))
