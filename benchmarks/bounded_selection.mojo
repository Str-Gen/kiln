"""Compare complete and bounded stable copies on offset Int32 spans."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan, MutSpan
from std.iter import filter
from std.testing import assert_equal

from datastructures import LanePredicate, PartitionCounts, copy_if
from value_timing import header, measure


@fieldwise_init
struct _Odd(LanePredicate):
    comptime dtype = DType.int32

    def matches[w: Int](self, x: SIMD[.int32, w]) -> SIMD[.bool, w]:
        return (x & 1).ne(0)


def _fill(n: Int, mode: Int) -> List[Int32]:
    var data = List[Int32](capacity=n + 1)
    data.append(-1)
    var state = UInt32(20261229)
    for i in range(n):
        state = state * 1664525 + 1013904223
        var sample = Int(state >> 26)
        var take: Bool
        match mode:
            case 0:
                take = False
            case 1:
                take = True
            case 2:
                take = i % 2 == 0
            case 3:
                take = sample == 0
            case 4 | 6:
                take = sample < 32
            case _:
                take = sample < 63
        data.append(Int32(2 * i + Int(take)))
    return data^


def _copy[
    w: Int
](data: ImmSpan[Int32, _], output: MutSpan[Int32, _]) -> PartitionCounts:
    comptime if w < 0:
        var used = 0
        for item in filter(data, lambda x: (x & 1) != 0):
            if used == len(output):
                # The upper bits carry the selected item's input position.
                return PartitionCounts(used, Int(item >> 1) - used)
            output[used] = item
            used += 1
        return PartitionCounts(used, len(data) - used)
    elif w == 0:
        return copy_if(data, output, lambda x: (x & 1) != 0)
    else:
        return copy_if[w](data, output, _Odd())


def _case(n: Int, mode: Int) raises:
    comptime widths = [-1, 0, 1, 4, 8, 16, 32, 64]
    comptime variants = len(widths)
    var data = _fill(n, mode)
    var cap = min(n, 13) if mode == 6 else n
    var expected = List[Int32](length=cap + 2, fill=-1)
    var counts = _copy[-1](data[1:], expected[1 : cap + 1])
    comptime for w in widths:
        var check = List[Int32](length=cap + 2, fill=-1)
        assert_equal(_copy[w](data[1:], check[1 : cap + 1]), counts)
        assert_equal(check, expected)
    var output = List[Int32](length=cap + 2, fill=-1)
    for sample in range(-2, 7):
        for turn in range(variants):
            comptime for j in range(variants):
                if (turn + sample + 2) % variants == j:
                    comptime w = widths[j]

                    def run() raises {data, cap, mut output} -> UInt64:
                        var c = _copy[w](
                            black_box(data)[1:], output[1 : cap + 1]
                        )
                        keep(output)
                        return UInt64(
                            c.consumed()
                            + 3 * c.matched
                            + Int(output[c.matched])
                            + 1
                        )

                    measure(mode, n, w, sample, run)


def main() raises:
    header()
    for n in [7, 65, 1024, 65539, 1048583]:
        for mode in range(7):
            _case(n, mode)
