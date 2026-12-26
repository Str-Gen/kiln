"""Compare adaptive summation policies on ragged column stop times."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.math import ldexp
from std.time import perf_counter_ns
from datastructures import (
    sum_series,
    sum_series_columns,
    SeriesAccumulator,
    PlainSeries,
    CompensatedSeries,
    SeriesResult,
)


def _table(columns: Int) -> List[Float64]:
    var data = List[Float64](capacity=1 + 64 * columns)
    data.append(0)
    for row in range(64):
        for j in range(columns):
            var x = Float64(1024 + (131 * j + 17 * row) % 1024) / 1024
            var y = ldexp(x, Int32(-(1 + j % 3) * row))
            data.append(-y if (j & row & 1) else y)
    return data^


def _evaluate[
    P: SeriesAccumulator, width: Int
](data: ImmSpan[Float64, _], columns: Int, relative: Float64) raises -> List[
    SeriesResult
]:
    comptime if width > 0:
        return sum_series_columns[width, P](
            data, columns, initial=0.25, relative=relative, consecutive=1
        )
    else:
        var results = List[SeriesResult](capacity=columns)
        for j in range(columns):

            def term(i: Int) {imm data, imm j, imm columns} -> Float64:
                return data[i * columns + j]

            results.append(
                sum_series[P](
                    term, 64, initial=0.25, relative=relative, consecutive=1
                )
            )
        return results^


def _sample[
    P: SeriesAccumulator
](data: ImmSpan[Float64, _], columns: Int, mode: Int, sample: Int) raises:
    var reps = max(1, 4096 // columns)
    var relative = Float64(1e-12) if mode & 1 else Float64(0)
    comptime for width in [0, 1, 2, 4, 8]:
        var checksum = Float64(0)
        var terms = 0
        var start = perf_counter_ns()
        for _ in range(reps):
            var results = _evaluate[P, width](
                data, columns, black_box(relative)
            )
            for r in results:
                checksum += r.value
                terms += r.terms
        keep(checksum)
        keep(terms)
        var elapsed = perf_counter_ns() - start
        if sample >= 0:
            print(
                columns,
                mode,
                width,
                sample,
                Float64(elapsed) / Float64(columns * reps),
                checksum,
                terms,
                sep=",",
            )


def main() raises:
    print("size,mode,width,sample,ns,checksum,terms")
    for columns in [3, 67, 1031]:
        var data = _table(columns)
        for mode in range(2):
            for sample in range(-2, 7):
                _sample[PlainSeries](Span(data)[1:], columns, mode, sample)
                _sample[CompensatedSeries](
                    Span(data)[1:], columns, mode + 2, sample
                )
