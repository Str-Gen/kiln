"""Integer quantization at both source precisions, including ties."""

from std.benchmark import black_box
from datastructures import (
    checked_cast_many,
    IntegerRounding,
    Truncate,
    RoundDown,
    RoundUp,
    RoundEven,
)
from conversion_inputs import samples, score
from value_timing import header, measure


def run[src: DType, dst: DType, P: IntegerRounding](n: Int, mode: Int) raises:
    var a = samples[src](n)
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def convert() raises {a} -> UInt64:
                        return score(checked_cast_many[dst, w, P](black_box(a)))

                    measure(mode, n, w, sample, convert)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        run[.float64, .int32, Truncate](n, 0)
        run[.float64, .int32, RoundDown](n, 1)
        run[.float64, .int32, RoundUp](n, 2)
        run[.float64, .int32, RoundEven](n, 3)
        run[.float32, .int16, Truncate](n, 4)
        run[.float32, .int16, RoundEven](n, 5)
