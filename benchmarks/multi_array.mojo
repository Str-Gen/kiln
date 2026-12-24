"""Separate padded allocation from checked coordinate mapping."""

from std.benchmark import black_box, keep
from std.collections import Array
from datastructures import MultiArray
from array_inputs import coordinates
from value_timing import header, measure


def map_batch[
    width: Int
](a: MultiArray[Int64, 3], p: Array[List[Int], 3]) raises -> UInt64:
    var n = len(p[0])
    var i = 0
    var sums = SIMD[.int, width](0)
    while i <= n - width:
        # SAFETY: all three coordinate columns have n elements.
        var block = Array[SIMD[.int, width], 3](fill=SIMD[.int, width](0))
        comptime for j in range(3):
            block[j] = p[j].unsafe_ptr().unsafe_load[width=width](i)
        sums += a.offsets(block)
        i += width
    var total = UInt64(sums.reduce_add())
    while i < n:
        total += UInt64(a.offset([p[0][i], p[1][i], p[2][i]]))
        i += 1
    return total


def run(n: Int) raises:
    var points = coordinates(n)
    var a = MultiArray[Int64, 3]([3, 5, n], fill=0, padding=3)
    for sample in range(-2, 7):

        def build() raises {n} -> UInt64:
            var x = MultiArray[Int64, 3](
                [3, 5, black_box(n)], fill=0, padding=3
            )
            keep(x.storage().unsafe_ptr())
            return UInt64(len(x.storage())) + UInt64(x[2, 4, n - 1])

        measure(0, n, 0, sample, build)
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def offsets() raises {a, points} -> UInt64:
                        return map_batch[w](black_box(a), black_box(points))

                    measure(1, n, w, sample, offsets)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        run(n)
