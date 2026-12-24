"""Count maximal runs, from long repeats through all distinct values."""
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from datastructures import AdjacentRun, adjacent_runs
from timing import header, measure


def _sample[width: Int](data: ImmSpan[Int, _], mode: Int):
    def operation(_iteration: Int) {data} -> Int:
        var out: List[AdjacentRun[Int]]
        comptime if width == 0:
            out = adjacent_runs(black_box(data))
        else:
            out = adjacent_runs[width](black_box(data))
        keep(out)
        return (
            len(out)
            + out[0].representative
            + out[len(out) // 2].count
            + out[len(out) - 1].representative
        )

    measure(
        String(mode),
        len(data),
        String(width),
        max(2, 32768 // len(data)),
        operation,
    )


def main():
    header()
    for n in [7, 33, 257, 4099, 65539]:
        for mode in range(5):
            var data: List[Int] = [-1]
            var state = UInt64(20261224)
            for i in range(n):
                state = state * 6364136223846793005 + 1442695040888963407
                if mode == 0:
                    data.append(8)
                elif mode == 1:
                    data.append(i // 65)
                elif mode == 2:
                    data.append(i // 4)
                elif mode == 3:
                    data.append(Int(state >> 63))
                else:
                    data.append(i)
            comptime for width in [0, 1, 2, 4, 8, 16]:
                _sample[width](Span(data)[1:], mode)
