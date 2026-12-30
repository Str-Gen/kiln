"""Time six ways to score a four-field record, including two layouts."""

from std.builtin.rebind import rebind_var
from datastructures import (
    TupleFold,
    TupleSlice,
    tuple_fold,
    tuple_join,
    tuple_pairs,
)
from value_timing import header, measure

comptime Row = Tuple[UInt8, UInt16, UInt32, UInt64]
comptime Left = Tuple[UInt8, UInt16]
comptime Right = Tuple[UInt32, UInt64]
comptime Chain = TupleFold[UInt8, UInt16, UInt32, UInt64, UInt64]


def _direct(a: UInt8, b: UInt16, c: UInt32, d: UInt64) -> UInt64:
    return ((51 + UInt64(a)) * 17 + UInt64(b)) * 289 + UInt64(c) * 17 + d


def _step[k: Int](var s: UInt64, x: Row.Ts[k]) raises -> UInt64:
    comptime if k == 0:
        return s * 17 + UInt64(rebind[UInt8](x))
    elif k == 1:
        return s * 17 + UInt64(rebind[UInt16](x))
    elif k == 2:
        return s * 17 + UInt64(rebind[UInt32](x))
    else:
        return s * 17 + rebind[UInt64](x)


def _widen[
    k: Int
](var s: Chain.States[k], x: Row.Ts[k]) raises -> Chain.States[k + 1]:
    comptime Out = Chain.States[k + 1]
    comptime if k == 0:
        return rebind_var[Out](
            UInt16(rebind[UInt8](s)) * 17 + UInt16(rebind[UInt8](x))
        )
    elif k == 1:
        return rebind_var[Out](
            UInt32(rebind[UInt16](s)) * 17 + UInt32(rebind[UInt16](x))
        )
    elif k == 2:
        return rebind_var[Out](
            UInt64(rebind[UInt32](s)) * 17 + UInt64(rebind[UInt32](x))
        )
    else:
        return rebind_var[Out](rebind[UInt64](s) * 17 + rebind[UInt64](x))


def _work[mode: Int](n: Int) raises:
    var rows = List[Row]()
    var halves = List[Tuple[Left, Right]]()
    comptime if mode == 2 or mode == 3:
        halves.reserve(n)
    else:
        rows.reserve(n)
    var x = UInt64(20261230)
    for _ in range(n):
        x = x * 6364136223846793005 + 1442695040888963407
        var a = UInt8(x >> 48)
        var b = UInt16(x >> 32)
        var c = UInt32(x)
        comptime if mode == 2 or mode == 3:
            halves.append(((a, b), (c, x)))
        else:
            rows.append((a, b, c, x))

    def visit() raises {n, rows, halves} -> UInt64:
        var trace = UInt64(0)
        for i in range(n):
            var value: UInt64
            comptime if mode == 2:
                var view = tuple_join(halves[i][0], halves[i][1])
                value = _direct(view[0], view[1], view[2], view[3])
            elif mode == 3:
                var first = UInt64(3)
                var last = UInt64(0)

                def add[
                    k: Int
                ](a: Left.Ts[k], b: Right.Ts[k]) raises {mut first, mut last}:
                    comptime if k == 0:
                        first = first * 17 + UInt64(rebind[UInt8](a))
                        last = last * 17 + UInt64(rebind[UInt32](b))
                    else:
                        first = first * 17 + UInt64(rebind[UInt16](a))
                        last = last * 17 + rebind[UInt64](b)

                tuple_pairs(halves[i][0], halves[i][1], add)
                value = first * 289 + last
            else:
                ref row = rows[i]
                comptime if mode == 0:
                    value = _direct(row[0], row[1], row[2], row[3])
                elif mode == 1:
                    var mid = TupleSlice[1, 3].apply(row.copy())
                    value = _direct(row[0], mid[0], mid[1], row[3])
                elif mode == 4:
                    value = tuple_fold(row, UInt64(3), _step)
                else:
                    value = Chain.apply(row, UInt8(3), _widen)
            trace = trace * 65599 + value
        return trace

    var reps = max(1, 16384 // n)
    for sample in range(-2, 7):
        measure(mode, n, 1, sample, visit, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099, 65539]:
        comptime for mode in range(6):
            _work[mode](n)
