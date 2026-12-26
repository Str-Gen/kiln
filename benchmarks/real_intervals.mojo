"""Outward enclosures over prebuilt interval inputs."""
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.memory import bitcast
from datastructures import RealInterval, interval_horner_many, IntervalRelation
from value_timing import header, measure

comptime I = RealInterval


def _bits(a: I) -> UInt64:
    return bitcast[.uint64](a.lower()) ^ bitcast[.uint64](a.upper())


def _batch[w: Int](n: Int, xs: ImmSpan[I, _], c: ImmSpan[I, _]) raises:
    def evaluate() raises {xs, c} -> UInt64:
        var y = interval_horner_many[w](black_box(c), black_box(xs))
        keep(y)
        return (
            _bits(y[0]) + 3 * _bits(y[len(y) // 2]) + 7 * _bits(y[len(y) - 1])
        )

    for sample in range(-2, 7):
        measure(4, n, w, sample, evaluate)


def _run(n: Int) raises:
    var points = List[I](capacity=n + 1)
    var sides = List[I](capacity=n + 1)
    for i in range(n + 1):
        var a = Float64((193 * i + 5) % 1021 - 510) / 512
        var b = Float64((37 * i + 17) % 479 + 1) / 512
        points.append(I(a, a + 0.03125))
        sides.append(I(b, b + 0.25))
    var x = ImmSpan(points)[1:]
    var y = ImmSpan(sides)[1:]
    var c = [
        I(0.1, 0.2),
        I(-0.5, 0.25),
        I(1.125),
        I(-3),
        I(0.125),
        I(0.375),
        I(0.7),
        I(1),
    ]

    def sets() raises {x, y} -> UInt64:
        var s = UInt64(0)
        for i in range(len(x)):
            s += _bits(x[i].hull(y[i])) ^ _bits(x[i].intersection(y[i]))
        return s

    def arithmetic() raises {x, y} -> UInt64:
        var s = UInt64(0)
        for i in range(len(x)):
            s += _bits((x[i] * y[i] + x[i]) / y[i])
        return s

    def crossing() raises {x, y} -> UInt64:
        var s = UInt64(0)
        for i in range(len(x)):
            var (a, b) = y[i].split_divide(x[i])
            s += _bits(a) ^ _bits(b) ^ _bits(x[i].square().sqrt())
        return s

    def relations() raises {x, y} -> UInt64:
        var s = UInt64(0)
        for i in range(len(x)):
            s += UInt64(x[i].certainly[IntervalRelation.lt](y[i])) + 3 * UInt64(
                x[i].possibly[IntervalRelation.le](y[i])
            )
        return s

    for j in range(-2, 7):
        measure(0, n, 1, j, sets)
        measure(1, n, 1, j, arithmetic)
        measure(2, n, 1, j, crossing)
        measure(3, n, 1, j, relations)
    comptime for w in [1, 2, 4, 8]:
        _batch[w](n, x, c)


def main() raises:
    header()
    for n in [19, 257, 2053]:
        _run(n)
