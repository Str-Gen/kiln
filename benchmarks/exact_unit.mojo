"""Exact readings and checked, atomic rescaling of whole counts."""

from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.os import abort
from std.time import perf_counter_ns
from datastructures import DimensionBase, DimensionSystem, ExactUnit, Rational
from timing import header, measure, report


struct Frame(DimensionBase):
    comptime symbol: StaticString = "fr"


struct Tick(DimensionBase):
    comptime symbol: StaticString = "s"


comptime S = DimensionSystem[Frame, Tick]
comptime D = S.Base[Frame]
comptime Gross = ExactUnit[D, 144]
comptime Dozen = ExactUnit[D, 12]
comptime Block = ExactUnit[D, 30000, 1001]
comptime Centi = ExactUnit[D, 1, 100]
comptime Second = ExactUnit[S.Base[Tick]]


def _draw(mut state: UInt64) -> UInt64:
    state = state * 6364136223846793005 + 1442695040888963407
    return state


def _reading(mut state: UInt64) raises -> Rational:
    var s = _draw(state)
    return Rational(Int64(s % 2000001) - 1000000, Int64((s >> 32) % 997) + 1)


def _batch[
    mode: Int
](data: ImmSpan[Int64, _], output: MutSpan[Int64, _], work: StringSpan) raises:
    var n = len(data)
    var iterations = max(1, 262144 // n)
    comptime for w in [1, 2, 4, 8, 16]:
        for sample in range(-2, 7):
            var checksum = 0
            var start = perf_counter_ns()
            for i in range(iterations):
                keep(data)
                comptime if mode == 0:
                    Gross().convert_counts[w](data, Centi(), output)
                elif mode == 1:
                    Block().convert_counts[w](data, Dozen(), output)
                else:
                    Centi().convert_counts[w](data, Gross(), output)
                keep(output)
                checksum += Int(output[(i * 997) % n])
            var elapsed = perf_counter_ns() - start
            report(
                work, n, String("w", w), sample, iterations, elapsed, checksum
            )


def _counts(n: Int) raises:
    var output = List[Int64](length=n + 1, fill=0)
    comptime for mode in range(3):
        var input = List[Int64](capacity=n + 1)
        input.append(0)
        var s = UInt64(20261230)
        for _ in range(n):
            var x = Int64(_draw(s) % 2000001) - 1000000
            input.append(
                x * Int64(1 if mode == 0 else (1001 if mode == 1 else 14400))
            )
        _batch[mode](
            ImmSpan(input)[1:],
            MutSpan(output)[1:],
            "expand" if mode == 0 else ("fraction" if mode == 1 else "reduce"),
        )


def _readings() raises:
    comptime n = 4099
    comptime reps = 4
    var a = List[Rational](capacity=n)
    var b = List[Rational](capacity=n)
    var s = UInt64(20261230)
    for _ in range(n):
        a.append(_reading(s))
        b.append(_reading(s))
    comptime for mode in range(5):

        def run(i: Int) {imm a, imm b} -> Int:
            keep(a)
            keep(b)
            var checksum = 0
            try:
                for j in range(n):
                    var x = Gross.Quantity(a[j])
                    var y = Dozen.Quantity(b[j])
                    comptime if mode == 0:
                        checksum += Int(x < y)
                    else:
                        var v: Rational
                        comptime if mode == 1:
                            v = (x + y).value()
                        elif mode == 2:
                            v = (x * Second.Quantity(b[j])).value()
                        elif mode == 3:
                            v = Block().convert(a[j], Dozen())
                        else:
                            v = Rational(a[j].numerator(), b[j].denominator())
                        checksum += Int(v.numerator()) + 3 * Int(
                            v.denominator()
                        )
            except:
                abort("unexpected rational error")
            return checksum

        comptime label = ["order", "sum", "product", "convert", "construct"][
            mode
        ]
        measure(label, n, "scalar", reps, run)


def main() raises:
    header()
    _counts(19)
    _counts(4099)
    _counts(131075)
    _readings()
