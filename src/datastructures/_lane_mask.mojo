"""One bit per SIMD lane, numbered in increasing input order."""
from std.memory import pack_bits
from std.sys import Endian


@inline(.always)
def _lane_mask[width: Int](mask: SIMD[.bool, width]) -> UInt64:
    comptime assert width in (1, 2, 4, 8, 16, 32, 64)
    comptime if width >= 8 and Endian.native() == Endian.little:
        return UInt64(pack_bits(mask))
    else:
        var bits = UInt64(0)
        comptime for lane in range(width):
            bits |= UInt64(mask[lane]) << UInt64(lane)
        return bits
