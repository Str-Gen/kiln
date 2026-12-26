"""Adaptive, bounded summation with compile-time accumulation policies."""

from std.collections import ImmSpan
from std.math import isfinite
from ._compensated import _compensated_add
from .series import SeriesStatus, SeriesResult, SeriesError, _options, _met


trait SeriesAccumulator:
    """Independent lane updates with an additive correction.

    Return the new (total, carry) after adding one finite term to each
    lane. The estimate is total + carry. Start with zero correction.
    Preserve column order and implement the same arithmetic for every
    width. Use no cross-lane state. Inactive lanes receive finite zeros
    and their result is discarded. A step takes O(width) work or less.
    """

    @staticmethod
    def add[
        width: Int
    ](
        total: SIMD[.float64, width],
        carry: SIMD[.float64, width],
        x: SIMD[.float64, width],
    ) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
        ...


struct PlainSeries(SeriesAccumulator):
    """Round after every addition with no correction."""

    @staticmethod
    def add[
        width: Int
    ](
        total: SIMD[.float64, width],
        carry: SIMD[.float64, width],
        x: SIMD[.float64, width],
    ) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
        return total + x, SIMD[.float64, width](0)


struct CompensatedSeries(SeriesAccumulator):
    """Neumaier summation with an independent correction for each lane."""

    @staticmethod
    def add[
        width: Int
    ](
        total: SIMD[.float64, width],
        carry: SIMD[.float64, width],
        x: SIMD[.float64, width],
    ) -> Tuple[SIMD[.float64, width], SIMD[.float64, width]]:
        return _compensated_add[width](total, carry, x)


def _check(
    max_terms: Int,
    initial: Float64,
    relative: Float64,
    absolute: Float64,
    consecutive: Int,
) raises SeriesError:
    _options(max_terms, relative, absolute)
    if consecutive <= 0:
        raise SeriesError.invalid_budget()
    if not isfinite(initial):
        raise SeriesError.nonfinite_initial()


def sum_series[
    P: SeriesAccumulator = CompensatedSeries
](
    term: Some[def(Int) -> Float64],
    max_terms: Int,
    initial: Float64 = 0,
    relative: Float64 = 1e-14,
    absolute: Float64 = 0,
    consecutive: Int = 2,
) raises SeriesError -> SeriesResult:
    """Add up to max_terms terms to a finite initial value.

    Borrow the callback and call once per visited index from zero. Require
    positive budget and run length and finite nonnegative tolerances.
    Stop after consecutive terms at most absolute + relative*abs(estimate)
    in magnitude. Both tolerances zero force all terms. Return an owned
    estimate with the last term's magnitude as a heuristic, without a
    certified truncation bound. Reject nonfinite terms or estimates.
    O(max_terms) fixed-cost steps and O(1) scratch.
    """
    _check(max_terms, initial, relative, absolute, consecutive)
    var total = initial
    var carry = Float64(0)
    var indicator = Float64(0)
    var run = 0
    for i in range(max_terms):
        var x = term(i)
        if not isfinite(x):
            raise SeriesError.nonfinite_term(i)
        total, carry = P.add[1](total, carry, x)
        var value = total + carry
        if not isfinite(value):
            raise SeriesError.arithmetic_range(i)
        indicator = abs(x)
        if _met(value, indicator, relative, absolute):
            run += 1
            if run == consecutive:
                return SeriesResult(value, i + 1, indicator, .tolerance_met)
        else:
            run = 0
    return SeriesResult(total + carry, max_terms, indicator, .budget_exhausted)


def _group[
    width: Int, P: SeriesAccumulator
](
    data: ImmSpan[Float64, _],
    columns: Int,
    start: Int,
    initial: Float64,
    relative: Float64,
    absolute: Float64,
    consecutive: Int,
    mut results: List[SeriesResult],
    mut fault: Int,
    mut arithmetic: Bool,
) raises SeriesError:
    comptime if width == 1:
        # Keep the scalar reference and all incomplete blocks on the
        # callback path, translating the error index to row-major order.
        def term(row: Int) {imm data, imm columns, imm start} -> Float64:
            return data[row * columns + start]

        try:
            results[start] = sum_series[P](
                term,
                len(data) // columns,
                initial,
                relative,
                absolute,
                consecutive,
            )
        except err:
            var offset: Int
            var range_failure = False
            if case .nonfinite_term(i) = err:
                offset = i * columns + start
            elif case .arithmetic_range(i) = err:
                offset = i * columns + start
                range_failure = True
            else:
                raise err
            if offset < fault:
                fault = offset
                arithmetic = range_failure
    else:
        comptime V = SIMD[.float64, width]
        comptime I = SIMD[DType.int, width]
        var adaptive = relative > 0 or absolute > 0
        var active = SIMD[.bool, width](fill=True)
        var total = V(initial)
        var carry = V(0)
        var run = I(0)
        var rows = len(data) // columns
        var ptr = data.unsafe_ptr()
        for i in range(rows):
            var offset = i * columns + start
            if offset >= fault:
                return
            # SAFETY: this group's entire width fits in each complete row.
            var raw = ptr.unsafe_load[width=width](offset)
            var valid = isfinite(raw)
            var x = (active & valid).select(raw, V(0))
            total, carry = P.add[width](total, carry, x)
            var value = total + carry
            var bad = active & ~(valid & isfinite(value))
            if bad.reduce_or():
                # Later groups can still contain an earlier row-major fault.
                comptime for lane in range(width):
                    if bad[lane] and offset + lane < fault:
                        fault = offset + lane
                        arithmetic = Bool(valid[lane])
                return
            if not adaptive:
                if i + 1 == rows:
                    comptime for lane in range(width):
                        results[start + lane] = SeriesResult(
                            value[lane], rows, abs(x[lane]), .budget_exhausted
                        )
                continue
            var indicator = abs(x)
            var small = indicator.le(V(absolute) + V(relative) * abs(value))
            run = small.select(run + 1, I(0))
            var met = run.eq(consecutive)
            var done = (met | SIMD[.bool, width](fill=i + 1 == rows)) & active
            if done.reduce_or():
                comptime for lane in range(width):
                    if done[lane]:
                        var status = SeriesStatus.budget_exhausted
                        if met[lane]:
                            status = SeriesStatus.tolerance_met
                        results[start + lane] = SeriesResult(
                            value[lane], i + 1, indicator[lane], status
                        )
                active &= ~done
                total = active.select(total, V(0))
                carry = active.select(carry, V(0))
                if not active.reduce_or():
                    return


def sum_series_columns[
    width: Int = 1, P: SeriesAccumulator = CompensatedSeries
](
    data: ImmSpan[Float64, _],
    columns: Int,
    initial: Float64 = 0,
    relative: Float64 = 1e-14,
    absolute: Float64 = 0,
    consecutive: Int = 2,
) raises SeriesError -> List[SeriesResult]:
    """Sum independent columns of a borrowed row-major table.

    Use sum_series options and stopping per column. Require one or more
    whole rows or an empty span with zero columns. Ignore terms after each
    column stops. Report the first failing flat index in row-major order.
    Use widths 1, 2, 4 or 8 with a scalar tail. O(len(data)) worst-case
    work, O(width) scratch and O(columns) owned output. No mutation.
    """
    comptime assert width in (1, 2, 4, 8), "series width must be 1, 2, 4 or 8"
    if (
        columns < 0
        or ((columns == 0) != (len(data) == 0))
        or (columns > 0 and len(data) % columns != 0)
    ):
        raise SeriesError.invalid_shape()
    _check(1, initial, relative, absolute, consecutive)
    var results = List[SeriesResult](
        length=columns, fill=SeriesResult(0, 0, 0, .budget_exhausted)
    )
    var fault = len(data)
    var arithmetic = False
    var j = 0
    while j <= columns - width:
        _group[width, P](
            data,
            columns,
            j,
            initial,
            relative,
            absolute,
            consecutive,
            results,
            fault,
            arithmetic,
        )
        j += width
    comptime if width > 1:
        while j < columns:
            _group[1, P](
                data,
                columns,
                j,
                initial,
                relative,
                absolute,
                consecutive,
                results,
                fault,
                arithmetic,
            )
            j += 1
    if fault < len(data):
        if arithmetic:
            raise SeriesError.arithmetic_range(fault)
        raise SeriesError.nonfinite_term(fault)
    return results^
