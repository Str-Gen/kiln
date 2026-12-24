"""Stable numeric sorting of finite floats across mantissas and signs."""
from std.benchmark import keep, black_box
from std.memory import bitcast
from datastructures import float_sort
from radix_inputs import finite_values
from timing import header, measure


def _score[dtype: DType](x: Scalar[dtype]) -> Int:
    comptime bits = DType.uint32 if dtype == .float32 else DType.uint64
    var u = UInt64(bitcast[bits](x))
    return Int((u ^ (u >> 16) ^ (u >> 32) ^ (u >> 48)) & 0x7FFFFFFF)


def _sample[dtype: DType, //, width: Int](data: List[Scalar[dtype]], mode: Int):
    def operation(_iteration: Int) {data} -> Int:
        var v = black_box(data).copy()
        comptime if width == 0:
            sort[stable=True](v)
        else:
            float_sort[width=width](Span(v))
        keep(v)
        return _score(v[0]) + _score(v[len(v) // 2]) + _score(v[len(v) - 1])

    measure(
        String(mode),
        len(data),
        String(width),
        max(2, 32768 // len(data)),
        operation,
    )


def main():
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in range(5):
            var a = finite_values[.float32](n, mode)
            var b = finite_values[.float64](n, mode)
            comptime for w in [0, 1, 2, 4, 8, 16]:
                _sample[w](a, mode)
                _sample[w](b, mode + 5)
