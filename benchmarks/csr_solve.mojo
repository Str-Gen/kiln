"""Time validation and repeated sparse triangular solves."""

from std.benchmark import keep
from std.os import abort
from datastructures import (
    CSRTriangular,
    CSRMatrix,
    SparseEntry,
    csr_lower,
    csr_upper,
)
from timing import header, measure


def _case[
    upper: Bool, unit: Bool, transpose: Bool
](name: StringSpan, n: Int, m: Int, band: Int) raises:
    var entries = List[SparseEntry]()
    var b = List[Float64](length=n * m + 1, fill=0)
    for i in range(n):
        var first = i if upper else max(0, i - band)
        var stop = min(n, i + band + 1) if upper else i + 1
        for j in range(first, stop):
            var a = Float64((3 * i + 5 * j) % 9 - 4) / 16
            if i == j:
                a = Float64(1 if unit else 2)
            elif (7 * i + 11 * j) % 5 == 0 or not a:
                continue
            if not unit or i != j:
                entries.append(SparseEntry(i, j, a))
            for col in range(m):
                var r = j if transpose else i
                var c = i if transpose else j
                b[1 + r * m + col] += a * Float64(
                    (17 * (c * m + col) + 3) % 29 - 14
                )
    var a = CSRMatrix(n, n, entries)
    var rhs = ImmSpan(b)[1:]
    comptime if not upper and not transpose and not unit:
        if m == 1:

            def check(i: Int) {imm a} -> Int:
                try:
                    var plan = csr_lower(a)
                    keep(plan)
                    return plan.order()
                except:
                    abort("invalid matrix")

            measure("validate", n, "kiln", max(4, 32768 // n), check)
    comptime if upper:
        _time[transpose](name, csr_upper[unit](a), rhs, n, m)
    else:
        _time[transpose](name, csr_lower[unit](a), rhs, n, m)


def _time[
    transpose: Bool, unit: Bool, o: ImmOrigin, upper: Bool
](
    name: StringSpan,
    view: CSRTriangular[unit, o, upper],
    rhs: ImmSpan[Float64, _],
    n: Int,
    m: Int,
):
    comptime for w in [1, 2, 4, 8]:

        def one(i: Int) {imm rhs, imm n, imm m, imm view} -> Int:
            try:
                var y = view.solve_many[w, transpose](rhs, m)
                keep(y)
                return Int(y[0] + y[n * m // 2] + y[n * m - 1])
            except:
                abort("invalid system")

        measure(name, n, String("w", w), max(1, 8192 // (n * m)), one)


def main() raises:
    header()
    for n in [17, 1025]:
        _case[False, False, False]("lower1", n, 1, 7)
        _case[True, True, False]("unit1", n, 1, 7)
        _case[False, False, True]("trans1", n, 1, 7)
        _case[False, False, False]("lower7", n, 7, 23)
        _case[False, False, False]("lower16", n, 16, 23)
        _case[True, True, False]("unit33", n, 33, 23)
        _case[False, False, True]("trans16", n, 16, 23)
