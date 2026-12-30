"""Time single-interval elementary enclosures on prebuilt inputs."""

from std.benchmark import black_box, keep
from std.collections import Array, ImmSpan
from std.math import nextafter, pi
from std.memory import bitcast
from datastructures import (
    RealInterval,
    interval_exp,
    interval_log,
    interval_sin,
    interval_cos,
)
from timing import header, measure

comptime I = RealInterval


def _time[op: Int](name: StringSpan, inputs: ImmSpan[I, _]):
    var mask = len(inputs) - 1

    def one(i: Int) {imm inputs, imm mask} -> Int:
        var x = black_box(inputs[i & mask])
        var y: I
        comptime if op == 0:
            y = interval_exp(x)
        elif op == 1:
            y = interval_log(x)
        elif op == 2:
            y = interval_sin(x)
        else:
            y = interval_cos(x)
        keep(y)
        var a = bitcast[.uint64](y.lower())
        var b = bitcast[.uint64](y.upper())
        return Int(
            ((a ^ (a >> 32)) * 2654435761 + (b ^ (b >> 32))) & 0xFFFFFFFF
        )

    measure(name, len(inputs), "kiln", 8192, one)


def _shared[op: Int](name: StringSpan, v: Array[Int, 8]):
    var points = List[I](capacity=8)
    for k in v:
        points.append(I(Float64(k) / 16))
    _time[op](name, points)


def main():
    header()
    # Prechecked points where both hosts give the same endpoints in
    # Boost.Interval and the high-precision panel. See review-wave73.
    _shared[0]("exp", [-192, -40, -8, -1, 4, 16, 66, 128])
    _shared[1]("log", [1, 8, 12, 20, 28, 36, 66, 312])
    _shared[2]("sin", [-11737, -779, -75, -24, 27, 73, 125, 427])
    _shared[3]("cos", [-8897, -302, -51, -1, 55, 104, 149, 402])

    var exps = List[I](capacity=4096)
    var logs = List[I](capacity=4096)
    var angles = List[I](capacity=4096)
    var large = List[I](capacity=4096)
    var fine = List[I](capacity=4096)
    var u = UInt64(20261230)
    for i in range(4096):
        u = u * 6364136223846793005 + 1442695040888963407
        var a = Float64(u >> 32) / 4194304 - 512
        var b = bitcast[.float64](u & UInt64(0x7FEFFFFFFFFFFFFF))
        exps.append(I(a, a + 0.125))
        logs.append(I(b, nextafter(b, Float64.max_finite)))
        angles.append(I(a, a + Float64(u & 65535) / 8192))
        large.append(I(b))
        fine.append(I(Float64(1 + (i & 31)) * Float64(pi) / 2))
    _time[0]("exp-span", exps)
    _time[1]("log-span", logs)
    _time[2]("sin-span", angles)
    _time[3]("cos-span", angles)
    _time[2]("sin-bits", large)
    _time[3]("cos-bits", large)
    _time[2]("sin-turns", fine)
    _time[3]("cos-turns", fine)
