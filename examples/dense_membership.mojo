"""Dense membership and bulk intersection over a runtime-sized universe."""
from datastructures import DynamicBitSet
from std.sys import simd_width_of


def main() raises:
    var active = DynamicBitSet(130)
    active.set(0)
    active.set(64)
    active.set(129)
    var allowed = DynamicBitSet(130, True)
    allowed.reset(64)
    comptime width = simd_width_of[UInt64]()
    print("intersection count:", active.intersection_count[width](allowed))
    print("SIMD-selected count:", active.count[width]())
    print("scalar count:", active.count[1]())
    var selected = active.bit_and[width](allowed)
    print("selected:", selected.count())
    selected.shift_right(1)
    print("contains 128:", selected.test(128))
    selected.resize(193, True)
    print("after growth:", selected.count())
