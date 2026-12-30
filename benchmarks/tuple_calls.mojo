"""Compare direct and adapted calls over scalar and unique-owner records."""

from std.benchmark import keep
from std.memory import OwnedPointer
from datastructures import TuplePermutation, bind_front, fused, unpack
from value_timing import header, measure

comptime Row = Tuple[UInt64, UInt32, UInt16, UInt8]
comptime OwnedRow = Tuple[UInt64, OwnedPointer[UInt32], UInt16, UInt8]


def _score(a: UInt64, b: UInt32, c: UInt16, d: UInt8) -> UInt64:
    return a * 65537 + UInt64(b) * 257 + UInt64(c) * 17 + UInt64(d)


def _owned(a: UInt64, b: OwnedPointer[UInt32], c: UInt16, d: UInt8) -> UInt64:
    return _score(a, b[], c, d)


def _work[mode: Int](n: Int) raises:
    var a = UInt64(20261230)
    var b = UInt32(17 * n + 3)
    var x = a
    var rows = List[Row](capacity=n)
    var owners = List[OwnedRow]()
    comptime if mode == 7:
        owners.reserve(n)
    for _ in range(n):
        x = x * 6364136223846793005 + 1442695040888963407
        var c = UInt16(x >> 48)
        var d = UInt8(x >> 32)
        comptime if mode == 7:
            owners.append((a, OwnedPointer(b), c, d))
        else:
            rows.append((a, b, c, d))

    var bound = bind_front(_score, (a, b))
    var read_row = fused(_score)
    var read_owned = fused(_owned)

    def visit() raises {n, rows, owners, bound, read_row, read_owned} -> UInt64:
        var trace = UInt64(0)
        for i in range(n):
            var value: UInt64
            comptime if mode == 7:
                value = read_owned(owners[i])
            else:
                ref row = rows[i]
                comptime if mode == 0:
                    value = _score(row[0], row[1], row[2], row[3])
                elif mode == 1:
                    value = unpack(_score, row)
                elif mode == 2:
                    var reordered = TuplePermutation[1, 3, 2, 0].apply(
                        (row[3], row[0], row[2], row[1])
                    )
                    value = unpack(_score, reordered)
                elif mode == 3:
                    value = bound(row[2], row[3])
                elif mode == 4:
                    value = read_row(row)
                elif mode == 5:
                    var current = bind_front(_score, (row[0], row[1]))
                    value = current(row[2], row[3])
                else:
                    var next = (row[0], OwnedPointer(row[1]), row[2], row[3])
                    keep(next[1])
                    value = read_owned(next)
            trace = trace * 65599 + value
        return trace

    var reps = max(1, 16384 // n)
    for sample in range(-2, 7):
        measure(mode, n, 1, sample, visit, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099, 65539]:
        comptime for mode in range(8):
            _work[mode](n)
