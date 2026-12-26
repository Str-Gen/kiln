"""Measure explicit Cohen transforms over prepared positive magnitudes."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import cohen_acceleration, cohen_acceleration_columns


def _table(n: Int, seeds: Int) -> List[Float64]:
    var data = List[Float64](capacity=1 + n * seeds)
    data.append(0)
    for s in range(seeds):
        for j in range(n):
            data.append(1 / (Float64(1 + (1 + s % 5) * j) + Float64(s) / 64))
    return data^


def _transpose(
    data: ImmSpan[Float64, _], n: Int, columns: Int
) -> List[Float64]:
    var out = List[Float64](capacity=1 + n * columns)
    out.append(0)
    for i in range(n):
        for j in range(columns):
            out.append(data[j * n + i])
    return out^


def _batch[n: Int](data: ImmSpan[Float64, _]) raises:
    for sample in range(-2, 7):
        comptime for width in [1, 2, 4, 8]:
            var start = perf_counter_ns()
            var results = cohen_acceleration_columns[n, width](data)
            var checksum = Float64(0)
            for x in results:
                checksum += x
            keep(checksum)
            var elapsed = perf_counter_ns() - start
            if sample >= 0:
                print(
                    n,
                    1,
                    width,
                    sample,
                    Float64(elapsed) / Float64(len(results)),
                    checksum,
                    len(data),
                    sep=",",
                )


def main() raises:
    print("size,mode,width,sample,ns,checksum,terms")
    comptime for n in [8, 16, 22, 32, 40]:
        var table = _table(n, 4096)
        var data = Span(table)[1:]
        for sample in range(-2, 7):
            comptime for width in [1, 2, 4, 8]:
                var checksum = Float64(0)
                var start = perf_counter_ns()
                for s in range(4096):
                    var i = black_box(s) * n
                    checksum += cohen_acceleration[n, width](data[i : i + n])
                keep(checksum)
                var elapsed = perf_counter_ns() - start
                if sample >= 0:
                    print(
                        n,
                        0,
                        width,
                        sample,
                        Float64(elapsed) / 4096,
                        checksum,
                        4096 * n,
                        sep=",",
                    )
        var all_data = _table(n, 4099)
        var matrix = _transpose(Span(all_data)[1:], n, 4099)
        _batch[n](Span(matrix)[1:])
