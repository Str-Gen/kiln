"""Time scalar adapters and direct arithmetic over the same inputs."""
from std.benchmark import keep
from datastructures import compose, flow, flip, partial
from value_timing import header, measure


def _scale(var x: Int) -> Int:
    return x * 5


def _diff(var x: Int, var y: Int) -> Int:
    return x * 7 - y


def _bound(x: Int, var y: Int) -> Int:
    return x * 7 - y


def _run(
    mode: Int, kind: Int, source: List[Int], function: Some[def(var Int) -> Int]
) raises:
    def sum_results() raises {source, function} -> UInt64:
        keep(source)
        var s = UInt64(0)
        for x in source:
            s += UInt64(function(x))
        keep(s)
        return s

    for j in range(-2, 7):
        measure(mode, len(source), kind, j, sum_results)


def _case(n: Int) raises:
    var xs = List[Int](capacity=n)
    for i in range(n):
        xs.append((17 * i + 53) % 1009)
    var b = n % 73 + 153

    def add(var x: Int) {b} -> Int:
        return x + b

    def outer(var x: Int) {b} -> Int:
        return (x + b) * 5

    def inner(var x: Int) {b} -> Int:
        return x * 5 + b

    def direct(var x: Int) {b} -> Int:
        return b * 7 - x

    var reversed = flip(_diff)

    def swap(var x: Int) {b, reversed} -> Int:
        return reversed(x, b)

    _run(0, 0, xs, outer)
    _run(0, 1, xs, compose(_scale, add))
    _run(1, 0, xs, inner)
    _run(1, 1, xs, flow(_scale, add))
    _run(2, 0, xs, direct)
    _run(2, 1, xs, swap)
    _run(3, 0, xs, direct)
    _run(3, 1, xs, partial(_bound, b))


def main() raises:
    header()
    for n in [1, 17, 257, 4096, 65539]:
        _case(n)
