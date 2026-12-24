"""General stable partition and independent signed integer lanes."""
from std.benchmark import keep
from datastructures import LanePredicate, stable_partition
from timing import header, measure


@fieldwise_init
struct Even(LanePredicate):
    comptime dtype = DType.int

    def matches[width: Int](self, x: SIMD[.int, width]) -> SIMD[.bool, width]:
        return (x & 1).eq(0)


def _sample[width: Int](data: List[Int], mode: Int):
    def operation(_iteration: Int) {data} -> Int:
        var values = data.copy()
        var cut: Int
        comptime if width == 0:
            cut = stable_partition(values, lambda v: (v & 1) == 0)
        else:
            cut = stable_partition[width](values, Even())
        keep(values)
        return (
            cut + values[0] + values[len(values) // 2] + values[len(values) - 1]
        )

    measure(
        String(mode),
        len(data),
        String(width),
        max(2, 32768 // len(data)),
        operation,
    )


def main():
    header()
    for n in [7, 33, 257, 4099, 65539]:
        for mode in range(5):
            var data = List[Int](capacity=n)
            var state = UInt64(20261224)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                var x = Int(state >> 60)
                var bit = 0
                if mode == 1:
                    bit = 1
                elif mode == 2:
                    bit = x % 2
                elif mode == 3:
                    bit = Int(x != 0)
                elif mode == 4:
                    bit = Int(i < n // 2)
                data.append(2 * i + bit)
            comptime for width in [0, 1, 2, 4, 8, 16]:
                _sample[width](data, mode)
