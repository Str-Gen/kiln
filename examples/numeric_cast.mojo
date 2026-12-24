"""Narrow packet lengths and inspect each rejected field."""

from datastructures import cast_lanes, checked_cast, checked_cast_many


def main() raises:
    var lengths: List[UInt32] = [64, 1500, 9000, 32, 0]
    print(checked_cast[.uint16](lengths[0]))
    print(checked_cast_many[.uint16, 4](lengths))
    var fields = SIMD[.int32, 4](-1, 1500, 65536, 0)
    var group = cast_lanes[.uint16](fields)
    print(group.values, group.below, group.above)
