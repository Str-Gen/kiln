"""Directional scans of pure lane predicates and adjacent comparisons."""

from std.bit import count_leading_zeros, count_trailing_zeros
from std.collections import ImmSpan
from ._lane_mask import _lane_mask
from .stable_partition import LanePredicate


@fieldwise_init
struct _Equals[d: DType](LanePredicate):
    comptime dtype = Self.d
    var value: Scalar[Self.d]

    def matches[width: Int](self, x: SIMD[Self.d, width]) -> SIMD[.bool, width]:
        return x.eq(self.value)


@inline(.always)
def _hit_index[
    width: Int, reverse: Bool, locate: Bool
](pos: Int, hit: SIMD[.bool, width]) -> Int:
    # A hit exists. A caller checking presence alone needs only an
    # index less than n. Bit zero always denotes the lowest address.
    comptime if not locate:
        return pos
    elif reverse:
        return pos + (63 - Int(count_leading_zeros(_lane_mask(hit))))
    else:
        return pos + Int(count_trailing_zeros(_lane_mask(hit)))


@inline(.always)
def _group_search[
    width: Int, reverse: Bool, locate: Bool = True
](n: Int, hit: Some[def(Int) -> SIMD[.bool, width]]) -> Int:
    # Require n>=width. Examine the leading group by itself so the
    # shortest searches end without evaluating a second group.
    comptime step = -width if reverse else width
    var i = n - width if reverse else 0
    var first = hit(i)
    if first.reduce_or():
        return _hit_index[width, reverse, locate](i, first)
    var left = n - width
    while left >= 4 * width:
        var any_hit = SIMD[.bool, width](fill=False)
        comptime for j in range(1, 5):
            any_hit |= hit(i + j * step)
        if any_hit.reduce_or():
            comptime if locate:
                break
            else:
                return i + step
        left -= 4 * width
        i += 4 * step
    # All earlier positions in scan order missed. An overlapping
    # last group cannot introduce an earlier hit or run past an end.
    while left > 0:
        var advance = min(left, width)
        i += -advance if reverse else advance
        left -= advance
        var m = hit(i)
        if m.reduce_or():
            return _hit_index[width, reverse, locate](i, m)
    return n


@inline(.always)
def _find_lane[
    dtype: DType,
    P: LanePredicate,
    //,
    width: Int,
    want: Bool,
    reverse: Bool = False,
    locate: Bool = True,
](values: ImmSpan[Scalar[dtype], _], test: P) -> Int:
    var n = len(values)
    comptime if width > 1:
        if n >= width:
            var src = values.unsafe_ptr()

            def block(i: Int) {src, test} -> SIMD[.bool, width]:
                # SAFETY: _group_search calls only for 0 <= i <= n-width.
                var x = src.unsafe_load[width=width](i)
                var yes = test.matches[width](rebind[SIMD[P.dtype, width]](x))
                comptime if want:
                    return yes
                else:
                    return ~yes

            return _group_search[width, reverse, locate](n, block)
    for k in range(n):
        var i = n - 1 - k if reverse else k
        if Bool(test.matches[1](rebind[Scalar[P.dtype]](values[i]))) == want:
            return i
    return n


struct _Hits[width: Int](Movable):
    # Scans monotonically with the same predicate and byte span.
    # Retain other hits from a group when the first one was consumed.
    var after: Int
    var pending: UInt64

    def __init__(out self):
        self.after = 0
        self.pending = 0

    @inline(.always)
    def next[
        P: LanePredicate
    ](mut self, data: ImmSpan[UInt8, _], start: Int, test: P) -> Int:
        comptime assert P.dtype == DType.uint8
        var i = start
        comptime if Self.width > 1:
            var src = data.unsafe_ptr()
            while True:
                while self.pending:
                    var pos = (
                        self.after
                        - Self.width
                        + Int(count_trailing_zeros(self.pending))
                    )
                    self.pending &= self.pending - 1
                    # A caller may have consumed this lane with a prior hit.
                    if pos >= start:
                        return pos
                i = max(self.after, start)
                if i > len(data) - Self.width:
                    break
                # SAFETY: the entire group fits. UInt8 requires only byte alignment.
                var group = src.unsafe_load[width=Self.width](i)
                self.after = i + Self.width
                self.pending = _lane_mask(
                    test.matches[Self.width](
                        rebind[SIMD[P.dtype, Self.width]](group)
                    )
                )
        return i + _find_lane[1, True](data[i:], test)
