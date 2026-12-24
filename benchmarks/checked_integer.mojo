"""Owned checked results, masked invalid rows and a late overflow."""

from std.benchmark import black_box, keep
from datastructures import CheckedOp, checked_integers, IntegerArithmeticError
from value_inputs import step
from value_timing import header, measure


def score(a: List[Int32]) -> UInt64:
    keep(a)
    var s = UInt64(0)
    for x in a:
        s += UInt64(x)
    return s


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        var a = List[Int32](capacity=n)
        var b = List[Int32](capacity=n)
        var live = List[Bool](capacity=n)
        var s = UInt64(437)
        for i in range(n):
            s = step(s)
            a.append(Int32(s & 32767) - 16384)
            b.append(Int32((s >> 32) & 1023) + 1)
            live.append(i % 7 != 2)
        var masked = a.copy()
        for i in range(n):
            if not live[i]:
                masked[i] = Int32.max
        var late = a.copy()
        late[n - 1] = Int32.max
        for sample in range(-2, 7):
            for turn in range(5):
                comptime for j in range(5):
                    if (turn + sample + 2) % 5 == j:
                        comptime w = 1 << j

                        def add() raises {a, b} -> UInt64:
                            return score(
                                checked_integers[CheckedOp.add, w](
                                    black_box(a), black_box(b)
                                )
                            )

                        def mul() raises {a, b} -> UInt64:
                            return score(
                                checked_integers[CheckedOp.multiply, w](
                                    black_box(a), black_box(b)
                                )
                            )

                        def divide() raises {a, b} -> UInt64:
                            return score(
                                checked_integers[CheckedOp.trunc_divide, w](
                                    black_box(a), black_box(b)
                                )
                            )

                        def skip() raises {masked, b, live} -> UInt64:
                            return score(
                                checked_integers[CheckedOp.add, w](
                                    black_box(masked), black_box(b), live
                                )
                            )

                        def fail_last() raises {late, b} -> UInt64:
                            try:
                                var r = checked_integers[CheckedOp.add, w](
                                    black_box(late), black_box(b)
                                )
                                keep(r)
                            except e:
                                if case .overflow(index) = e:
                                    return UInt64(index)
                            raise Error("expected overflow")

                        measure(0, n, w, sample, add)
                        measure(1, n, w, sample, mul)
                        measure(2, n, w, sample, divide)
                        measure(3, n, w, sample, skip)
                        measure(4, n, w, sample, fail_last)
