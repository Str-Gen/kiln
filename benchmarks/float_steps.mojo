"""One-thread binary64 batches. All variants materialize and consume results."""

from std.benchmark import keep
from std.collections import ImmSpan
from std.math import inf, nextafter, ulp
from std.memory import bitcast
from datastructures import (
    epsilon_difference,
    epsilon_difference_many,
    float_advance,
    float_advance_many,
    float_distance_many,
    float_spacing_many,
    relative_difference,
    relative_difference_many,
)
from timing import header, measure


def _bench[
    dtype: DType
](
    name: StringSpan,
    variant: StringSpan,
    expected: List[Scalar[dtype]],
    op: Some[def() raises -> List[Scalar[dtype]]],
) raises:
    if op() != expected:
        raise Error("binary64 batch preflight failed")

    def timed(rep: Int) {op} -> Int:
        try:
            var result = op()
            keep(result)
            var last = result[len(result) - 1]
            comptime if dtype == DType.float64:
                var bits = bitcast[.uint64](result[0]) ^ bitcast[.uint64](last)
                return Int((bits ^ (bits >> 32)) & 0x7FFFFFFF)
            else:
                comptime assert dtype == DType.int128
                return Int(result[0] + last)
        except:
            return -1

    var n = len(expected)
    measure(name, n, variant, max(1, 65536 // n), timed)


def _case(x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]) raises:
    var n = len(x)

    def neighbors() raises {x, n} -> List[Float64]:
        var out = List[Float64](length=n, fill=0)
        for i in range(n):
            out[i] = nextafter(x[i], inf[.float64]())
        return out^

    def gaps() raises {x, n} -> List[Float64]:
        var out = List[Float64](length=n, fill=0)
        for i in range(n):
            out[i] = ulp(x[i])
        return out^

    var near = neighbors()
    var spacing = gaps()
    var far = List[Float64](capacity=n)
    var counts = List[Int128](capacity=n)
    var relative = List[Float64](capacity=n)
    var epsilon = List[Float64](capacity=n)
    for i in range(n):
        far.append(float_advance(x[i], 1000003))
        counts.append(Int128(1 + i % 31))
        relative.append(relative_difference(x[i], y[i]))
        epsilon.append(epsilon_difference(x[i], y[i]))
    _bench("advance1", "stdlib", near, neighbors)
    _bench("spacing", "stdlib", spacing, gaps)
    comptime for w in [1, 2, 4, 8]:

        def next_value() raises {x} -> List[Float64]:
            return float_advance_many[w](x, Int128(1))

        def jump() raises {x} -> List[Float64]:
            return float_advance_many[w](x, Int128(1000003))

        def distances() raises {x, y} -> List[Int128]:
            return float_distance_many[w](x, y)

        def ulps() raises {x} -> List[Float64]:
            return float_spacing_many[w](x)

        def errors() raises {x, y} -> List[Float64]:
            return relative_difference_many[w](x, y)

        def units() raises {x, y} -> List[Float64]:
            return epsilon_difference_many[w](x, y)

        _bench("advance1", String(w), near, next_value)
        _bench("advanceN", String(w), far, jump)
        _bench("distance", String(w), counts, distances)
        _bench("spacing", String(w), spacing, ulps)
        _bench("relative", String(w), relative, errors)
        _bench("epsilon", String(w), epsilon, units)


def main() raises:
    header()
    for n in [7, 33, 257, 4099, 65537]:
        var a: List[Float64] = [0]
        var b: List[Float64] = [0]
        var state = UInt64(20261230)
        for i in range(n):
            state = state * 6364136223846793005 + 1442695040888963407
            var raw = (state & 0x800FFFFFFFFFFFFF) | (
                UInt64(959 + i % 128) << 52
            )
            var x = bitcast[.float64](raw)
            a.append(x)
            b.append(float_advance(x, Int128(1 + i % 31)))
        _case(a[1:], b[1:])
