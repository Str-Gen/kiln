"""Ignore inactive records and inspect an entire checked result group."""

from datastructures import (
    CheckedOp,
    checked_integers,
    checked_integer,
    checked_lanes,
)


def main() raises:
    var cents: List[Int32] = [125, 350, Int32.max, 700, 25]
    var units: List[Int32] = [3, 1, 2, 2, 0]
    var active: List[Bool] = [True, True, False, True, True]
    print(checked_integers[CheckedOp.multiply, 4](cents, units, active))
    print(checked_integer[CheckedOp.floor_divide](Int32(-13), Int32(5)))
    var q = checked_lanes[CheckedOp.add](
        SIMD[.int8, 4](2, 3, 127, -128), SIMD[.int8, 4](2, 2, 1, -1)
    )
    print(q.values, q.overflow)
