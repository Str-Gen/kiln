"""Time single binary64 interval images on prebuilt inputs."""

from std.benchmark import black_box, keep
from std.collections import Array, ImmSpan
from std.memory import bitcast
from datastructures import (
    RealInterval,
    interval_sinh,
    interval_cosh,
    interval_tanh,
    interval_atan,
)
from timing import header, measure

comptime I = RealInterval


def _time(name: StringSpan, inputs: ImmSpan[I, _], op: Some[def(I) -> I]):
    var mask = len(inputs) - 1

    def one(i: Int) {imm inputs, imm mask, imm op} -> Int:
        var y = op(black_box(inputs[i & mask]))
        keep(y)
        var a = bitcast[.uint64](y.lower())
        var b = bitcast[.uint64](y.upper())
        return Int(
            ((a ^ (a >> 32)) * 2654435761 + (b ^ (b >> 32))) & 0xFFFFFFFF
        )

    measure(name, len(inputs), "kiln", 8192, one)


def _shared(
    name: StringSpan,
    v: Array[Int, 8],
    op: Some[def(I) -> I],
    span: Bool = False,
):
    var points = List[I](capacity=8)
    for k in v:
        var x = Float64(k) / Float64(32 if span else 16)
        points.append(I(x, x + 0.125 if span else x))
    _time(name, points, op)


def main():
    header()
    _shared("sinh", [-7, 2, 8, 15, 63, 1000, 7000, 11356], interval_sinh)
    _shared("cosh", [-11356, -700, -16, -2, 4, 39, 700, 4000], interval_cosh)
    _shared("tanh", [-13, -6, 9, 16, 32, 64, 120, 280], interval_tanh)
    _shared(
        "atan", [-1201, -134, -36, -17, 0, 33, 92, 1538], interval_atan, True
    )
    var spans = List[I](capacity=4096)
    var small = List[I](capacity=4096)
    var moderate = List[I](capacity=4096)
    var wide = List[I](capacity=4096)
    var u = UInt64(20261230)
    for _ in range(4096):
        u = u * 6364136223846793005 + 1442695040888963407
        var x = Float64(u >> 32) / 4194304 - 512
        var y = x / 32
        spans.append(I(x, x + 0.125))
        small.append(I(x / 1024))
        moderate.append(I(y, y + 0.125))
        wide.append(I(bitcast[.float64](u & UInt64(0x7FEFFFFFFFFFFFFF))))
    _time("sinh-span", spans, interval_sinh)
    _time("cosh-span", spans, interval_cosh)
    _time("tanh-span", moderate, interval_tanh)
    _time("atan-span", moderate, interval_atan)
    _time("sinh-small", small, interval_sinh)
    _time("tanh-small", small, interval_tanh)
    _time("atan-small", small, interval_atan)
    _time("atan-bits", wide, interval_atan)
