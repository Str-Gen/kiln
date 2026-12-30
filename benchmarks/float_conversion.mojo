"""Time checked floating spans and active lane diagnostics on offset inputs."""

from std.benchmark import black_box, keep
from std.bit import pop_count
from std.collections import ImmSpan
from std.memory import bitcast
from std.os import abort
from datastructures import (
    checked_float_cast_many,
    float_cast_lanes,
    FloatCastMode,
)
from datastructures._lane_mask import _lane_mask
from timing import header, measure


def _tag(x: Float64) -> Int:
    var word = bitcast[.uint64](x)
    return Int(UInt32(word ^ (word >> 32)))


def _score[d: DType](outp: List[Scalar[d]]) -> Int:
    keep(outp)
    var n = len(outp)
    return (
        _tag(outp[0].cast[.float64]())
        + 3 * _tag(outp[n // 2].cast[.float64]())
        + 11 * _tag(outp[n - 1].cast[.float64]())
    )


def _width[w: Int]() -> String:
    comptime if w == 1:
        return "w1"
    elif w == 2:
        return "w2"
    elif w == 4:
        return "w4"
    elif w == 8:
        return "w8"
    else:
        return "w16"


def _convert[
    s: DType, //, t: DType, mode: FloatCastMode = .nearest
](work: StringSpan, src: ImmSpan[Scalar[s], _], expected: Int = -1):
    var n = len(src)
    var reps = max(4, 32768 // n)
    comptime for w in [1, 2, 4, 8, 16]:

        def one(i: Int) {imm src, expected} -> Int:
            try:
                var output = checked_float_cast_many[t, w, mode](black_box(src))
                if expected >= 0:
                    abort("missing cast error")
                return _score(output)
            except err:
                if case .positive_overflow(index) = err:
                    if index == expected:
                        return index + 1
                abort("unexpected cast error")

        measure(work, n, _width[w](), reps, one)


def _masks(values: ImmSpan[Float64, _]):
    var n = len(values)
    comptime for w in [1, 2, 4, 8, 16]:

        def query(i: Int) {imm values, n} -> Int:
            var count = 0
            var k = 0
            var src = black_box(values).unsafe_ptr()
            comptime for width in [w, 1]:
                while n - k >= width:
                    # SAFETY: a full group remains in the borrowed span.
                    var x = src.unsafe_load[width=width](k)
                    var y = float_cast_lanes[.float32, .exact](x)
                    count += Int(pop_count(_lane_mask(y.errors())))
                    count += 3 * Int(pop_count(_lane_mask(y.above)))
                    k += width
            return count

        measure("classify", n, _width[w](), max(4, 32768 // n), query)


def _run(n: Int):
    var a = List[Int32](capacity=n + 1)
    var b = List[Int64](capacity=n + 1)
    var x = List[Float64](capacity=n + 1)
    var exact = List[Float64](capacity=n + 1)
    var mixed = List[Float64](capacity=n + 1)
    var u = UInt64(20261230)
    for i in range(n + 1):
        u = u * 6364136223846793005 + 1442695040888963407
        var key = Int32(u >> 32)
        var sample = Float64(key) * 1e-5
        a.append(key)
        b.append(Int64(u))
        x.append(sample)
        exact.append(Float64(key % 12345) / 32)
        mixed.append(Float64(1e100) if i % 8 == 0 else sample)

    _convert[.float32]("i32", a[1:])
    _convert[.float64]("i64", b[1:])
    _convert[.float32]("narrow", x[1:])
    _convert[.float16]("half", x[1:])
    _convert[.float32, .exact]("exact", exact[1:])
    _convert[.float32, .saturating]("clip", mixed[1:])
    _masks(mixed[1:])
    for index in [0, n // 2, n - 1]:
        var old = x[index + 1]
        x[index + 1] = 1e100
        if index == 0:
            _convert[.float32]("early", x[1:], index)
        elif index == n - 1:
            _convert[.float32]("late", x[1:], index)
        else:
            _convert[.float32]("middle", x[1:], index)
        x[index + 1] = old


def main():
    header()
    for n in [7, 257, 4099, 65539]:
        _run(n)
