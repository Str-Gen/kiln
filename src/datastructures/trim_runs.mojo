"""Trim external separator runs and compress or replace internal ones."""

from std.bit import count_trailing_zeros, pop_count
from std.collections import ImmSpan
from ._lane_mask import _lane_mask
from .ascii_trim import ASCIIWhitespace, BytePredicate, trim_ascii
from .byte_replace import _copy_input, _replace_size
from .text_operations import TextError


@inline(.always)
def _group[
    width: Int, P: BytePredicate
](data: ImmSpan[UInt8, _], i: Int) -> UInt64:
    # SAFETY: both callers have at least width initialized bytes at i.
    var x = data.unsafe_ptr().unsafe_load[width=width](i)
    return _lane_mask(P.matches[width](x))


def _counts[
    width: Int, P: BytePredicate
](data: ImmSpan[UInt8, _]) -> Tuple[Int, Int]:
    var clear = len(data)
    var runs = 0
    var prev = UInt64(0)
    var i = 0
    comptime if width > 1:
        while i <= len(data) - width:
            var bits = _group[width, P](data, i)
            clear -= Int(pop_count(bits))
            runs += Int(pop_count(bits & ~((bits << 1) | prev)))
            prev = bits >> UInt64(width - 1)
            i += width
    while i < len(data):
        var hit = P.matches[1](data[i])
        clear -= Int(hit)
        runs += Int(hit and not prev)
        prev = UInt64(hit)
        i += 1
    return clear, runs


def _write[
    width: Int, P: BytePredicate, replace: Bool
](data: ImmSpan[UInt8, _], fill: ImmSpan[UInt8, _], size: Int) -> List[UInt8]:
    var result = List[UInt8](capacity=size)
    var start = 0
    var head = -1

    @inline(.always)
    def transition(pos: Int) {data, fill, mut start, mut head, mut result}:
        if head < 0:
            if pos - start == 1:
                result.append(data[start])
            else:
                result.extend(data[start:pos])
            head = pos
        else:
            comptime if replace:
                if len(fill) == 1:
                    result.append(fill[0])
                elif len(fill):
                    result.extend(fill)
            else:
                result.append(data[head])
            head = -1
            start = pos

    var i = 0
    comptime if width > 1:
        var prev = UInt64(0)
        while i <= len(data) - width:
            var bits = _group[width, P](data, i)
            # XOR marks every change in class including a block seam.
            var edges = bits ^ ((bits << 1) | prev)
            comptime if width < 64:
                edges &= (UInt64(1) << UInt64(width)) - 1
            while edges:
                transition(i + Int(count_trailing_zeros(edges)))
                edges &= edges - 1
            prev = bits >> UInt64(width - 1)
            i += width
    while i < len(data):
        if P.matches[1](data[i]) != (head >= 0):
            transition(i)
        i += 1
    # The input was trimmed on both sides, so it ends outside a run.
    result.extend(data[start:])
    return result^


def trim_runs[
    width: Int = 1, P: BytePredicate = ASCIIWhitespace
](data: ImmSpan[UInt8, _]) -> List[UInt8]:
    """Trim both edges and retain the first byte of every internal match run.

    Borrow without mutation. Own the result, empty on empty or
    all-matching data. Use a pure byte predicate and width 1, 8, 16,
    32 or 64. O(n+1) time and O(1) scratch, plus the output.
    """
    var inner = trim_ascii[width, P](data)
    var (clear, runs) = _counts[width, P](inner)
    if clear + runs == len(inner):
        return _copy_input(inner)
    return _write[width, P, False](inner, inner[:0], clear + runs)


def trim_fill[
    width: Int = 1, P: BytePredicate = ASCIIWhitespace
](data: ImmSpan[UInt8, _], fill: ImmSpan[UInt8, _]) raises TextError -> List[
    UInt8
]:
    """Trim both edges and replace each internal match run by fill once.

    Empty fill deletes runs. Empty or all-matching input gives an empty
    list. Borrow both inputs unchanged for the call, allowing overlap.
    Return owned bytes. Detect output length overflow before allocation.
    With a pure predicate, width 1, 8, 16, 32 or 64 and result size z,
    use O(n+z+1) time, O(1) scratch and z output bytes.
    """
    var inner = trim_ascii[width, P](data)
    var (clear, runs) = _counts[width, P](inner)
    if not runs:
        return _copy_input(inner)
    var size = _replace_size(clear, 0, len(fill), runs)
    return _write[width, P, True](inner, fill, size)
