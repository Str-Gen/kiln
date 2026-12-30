"""Shared extension rules on the final filename, independent of separators."""
from std.collections import ImmSpan
from ._lane_search import _find_lane
from .stable_partition import LanePredicate


@fieldwise_init
struct _Dot(LanePredicate):
    comptime dtype = DType.uint8

    def matches[w: Int](self, c: SIMD[.uint8, w]) -> SIMD[.bool, w]:
        return c.eq(46)


def _extension_start[width: Int](name: ImmSpan[UInt8, _]) -> Int:
    # Ignore an initial dot and both bytes of the parent component.
    var n = len(name)
    if n < 2 or (n == 2 and name[0] == 46 and name[1] == 46):
        return n
    var i = _find_lane[width, True, True](name[1:], _Dot())
    # The miss sentinel is the suffix length, so adding one yields n.
    return i + 1
