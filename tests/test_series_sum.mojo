from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import ArcPointer
from std.math import inf, nan
from datastructures import (
    sum_series,
    sum_series_columns,
    SeriesAccumulator,
    PlainSeries,
    CompensatedSeries,
    SeriesStatus,
    SeriesError,
    CompensatedSum,
)


struct TestKahan(SeriesAccumulator):
    @staticmethod
    def add[
        width: Int
    ](
        total: SIMD[DType.float64, width],
        carry: SIMD[DType.float64, width],
        x: SIMD[DType.float64, width],
    ) -> Tuple[SIMD[DType.float64, width], SIMD[DType.float64, width]]:
        var y = x + carry
        var next = total + y
        return next, y - (next - total)


def test_tolerance_and_budget() raises:
    var calls = ArcPointer(Int(0))

    def half(i: Int) {imm calls} -> Float64:
        calls[] += 1
        return Float64(0.5) ** Float64(i)

    var r = sum_series(half, 64, absolute=0.125, relative=0, consecutive=2)
    assert_equal(r.status, SeriesStatus.tolerance_met)
    assert_equal(r.terms, 5)
    assert_equal(calls[], 5)
    assert_equal(r.value, 1.9375)
    assert_equal(r.indicator, 0.0625)
    var limited = sum_series(half, 5, relative=0, absolute=0, initial=0.5)
    assert_equal(limited.status, SeriesStatus.budget_exhausted)
    assert_equal(limited.value, 2.4375)
    assert_equal(calls[], 10)
    with assert_raises(error=SeriesError.invalid_budget()):
        _ = sum_series(half, 0)
    with assert_raises(error=SeriesError.invalid_budget()):
        _ = sum_series(half, 3, consecutive=0)
    with assert_raises(error=SeriesError.invalid_tolerance()):
        _ = sum_series(half, 3, relative=inf[DType.float64]())
    assert_equal(calls[], 10)


def test_compensation_and_policy() raises:
    var seq: List[Float64] = [1e17, 1, -1e17, 4, 0, -1]
    var acc = CompensatedSum()
    for x in seq:
        acc.add(x)

    def term(i: Int) {imm seq} -> Float64:
        return seq[i]

    var accurate = sum_series[CompensatedSeries](term, len(seq), relative=0)
    assert_equal(accurate.value, 4.0)
    assert_equal(accurate.value, acc.value())
    assert_equal(sum_series[PlainSeries](term, len(seq), relative=0).value, 3.0)
    assert_equal(sum_series[TestKahan](term, len(seq), relative=0).value, 3.0)


def test_series_columns_and_stops() raises:
    for columns in range(1, 20):
        var table = List[Float64]()
        table.append(-1)
        for i in range(45):
            for j in range(columns):
                table.append(1 / Float64(1 << min(50, i * (1 + j % 4))))
        var rows = Span(table)[1:]
        _check_columns[PlainSeries](rows, columns)
        _check_columns[CompensatedSeries](rows, columns)
        _check_columns[TestKahan](rows, columns)


def _check_columns[
    P: SeriesAccumulator
](rows: ImmSpan[Float64, _], columns: Int) raises:
    var ref1 = sum_series_columns[1, P](rows, columns, absolute=1e-8)
    for j in range(columns):

        def term(i: Int) {imm rows, imm columns, imm j} -> Float64:
            return rows[i * columns + j]

        var direct = sum_series[P](term, 45, absolute=1e-8)
        assert_equal(ref1[j].value, direct.value)
        assert_equal(ref1[j].terms, direct.terms)
    comptime for width in [2, 4, 8]:
        var got = sum_series_columns[width, P](rows, columns, absolute=1e-8)
        for j in range(columns):
            assert_equal(got[j].value, ref1[j].value)
            assert_equal(got[j].indicator, ref1[j].indicator)
            assert_equal(got[j].terms, ref1[j].terms)
            assert_equal(got[j].status, ref1[j].status)


def test_isolated_small_term_and_inactive_lanes() raises:
    var table: List[Float64] = [1, 2, 0, 0, 0, 1, nan[DType.float64](), 2]
    var r = sum_series_columns[2](table, 2, absolute=0.1, relative=0)
    assert_equal(r[0].status, SeriesStatus.tolerance_met)
    assert_equal(r[0].terms, 3)
    assert_equal(r[1].status, SeriesStatus.budget_exhausted)
    assert_equal(r[1].value, 5.0)
    assert_equal(len(sum_series_columns[4](List[Float64](), 0)), 0)


def test_invalid_inputs_and_earliest_fault() raises:
    with assert_raises(error=SeriesError.nonfinite_term(2)):
        _ = sum_series(
            lambda (i: Int): nan[DType.float64]() if i == 2 else Float64(1), 5
        )
    with assert_raises(error=SeriesError.arithmetic_range(1)):
        _ = sum_series(lambda (i: Int): Float64(1e308), 4)
    with assert_raises(error=SeriesError.invalid_shape()):
        _ = sum_series_columns(List[Float64](), 2)
    with assert_raises(error=SeriesError.invalid_shape()):
        _ = sum_series_columns(List[Float64](length=3, fill=1), 2)
    var invalid = List[Float64](length=45, fill=1)
    invalid[9] = inf[DType.float64]()
    invalid[8] = nan[DType.float64]()
    comptime for width in [1, 2, 4, 8]:
        with assert_raises(error=SeriesError.nonfinite_term(8)):
            _ = sum_series_columns[width](invalid, 9)


def test_exact_dyadic_columns_and_cancellation() raises:
    var data = List[Float64]()
    var sums = SIMD[DType.int64, 8](0)
    var seed = UInt64(20261224)
    for _ in range(173):
        for lane in range(8):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var x = Int64(seed >> 43) - 1048576
            sums[lane] += x
            data.append(Float64(x) / 1024)
    comptime for w in [1, 2, 4, 8]:
        var sums1 = sum_series_columns[w](data, 8, relative=0, initial=0.125)
        for lane in range(8):
            assert_equal(sums1[lane].value, Float64(sums[lane]) / 1024 + 0.125)
            assert_equal(sums1[lane].terms, 173)
        var c = List[Float64]()
        for x in [Float64(1e17), Float64(1), Float64(-1e17)]:
            for _ in range(11):
                c.append(x)
        for r in sum_series_columns[w](c, 11, relative=0):
            assert_equal(r.value, 1.0)


def test_options_and_earliest_arithmetic_failure() raises:
    with assert_raises(error=SeriesError.nonfinite_initial()):
        _ = sum_series(
            lambda (i: Int): Float64(0), 10, initial=nan[DType.float64]()
        )
    var bad = List[Float64](length=27, fill=1)
    bad[7] = Float64.max_finite
    bad[16] = Float64.max_finite
    bad[17] = inf[DType.float64]()
    bad[18] = nan[DType.float64]()
    comptime for w in [1, 2, 4, 8]:
        with assert_raises(error=SeriesError.arithmetic_range(16)):
            _ = sum_series_columns[w](bad, 9)
        with assert_raises(error=SeriesError.invalid_shape()):
            _ = sum_series_columns[w](bad, 0)
        with assert_raises(error=SeriesError.invalid_shape()):
            _ = sum_series_columns[w](bad, -1)


def test_exact_stdlib_reduction() raises:
    var data = List[Float64]()
    var expected = List[Float64]()
    for row in range(8):
        for j in range(13):
            data.append(Float64((row * 31 + j * 19) % 53 - 26) / 128)
    for j in range(13):
        var block = SIMD[.float64, 8](0)
        for i in range(8):
            block[i] = data[13 * i + j]
        expected.append(block.reduce_add())
    comptime for width in [1, 2, 4, 8]:
        var results = sum_series_columns[width, PlainSeries](
            data, 13, relative=0
        )
        for j in range(13):
            assert_equal(results[j].value, expected[j])
            assert_equal(results[j].terms, 8)
            assert_equal(results[j].status, SeriesStatus.budget_exhausted)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
