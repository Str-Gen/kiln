"""Cohen–Rodriguez Villegas–Zagier acceleration of alternating series."""

from std.builtin.globals import global_constant
from std.collections import Array, ImmSpan
from std.math import isfinite
from ._compensated import _Compensated, _compensated_add
from .series import SeriesError


def _weights[terms: Int]() -> Array[Float64, terms]:
    # D_n = T_n(3). Generate integer coefficients once per term count.
    comptime W = SIMD[DType.int128, 1]
    var older = W(1)
    var d = W(3)
    for _ in range(1, terms):
        older, d = d, d * 6 - older
    var b = W(-1)
    var c = -d
    var result = Array[Float64, terms](fill=0)
    for k in range(terms):
        c = b - c
        result[k] = Float64(c) / Float64(d)
        # Exact division of the adjacent signed Chebyshev coefficients.
        b = b * W(2 * (k + terms) * (k - terms)) // W((2 * k + 1) * (k + 1))
    return result^


def _validate(x: Float64, i: Int) raises SeriesError:
    if not isfinite(x):
        raise SeriesError.nonfinite_term(i)
    if x < 0:
        raise SeriesError.negative_magnitude(i)


def _dot[
    terms: Int, width: Int
](
    magnitudes: ImmSpan[Float64, _], scale: Float64
) raises SeriesError -> Float64:
    comptime table = _weights[terms]()
    ref weights = global_constant[table]()
    var acc = _Compensated()
    var i = 0
    comptime if width > 1 and width <= terms:
        var src = magnitudes.unsafe_ptr()
        var coeff = weights.unsafe_ptr()
        while i <= terms - width:
            # SAFETY: both arrays have exactly terms entries. Each load
            # ends at or before that bound, with scalar alignment.
            var x = src.unsafe_load[width=width](i)
            var w = coeff.unsafe_load[width=width](i)
            if (~isfinite(x) | x.lt(0)).reduce_or():
                comptime for lane in range(width):
                    _validate(x[lane], i + lane)
            var product = (x * scale) * w
            comptime for lane in range(width):
                acc.add(product[lane])
            i += width
    while i < terms:
        var x = magnitudes[i]
        _validate(x, i)
        acc.add((x * scale) * weights[i])
        i += 1
    return acc.value()


def cohen_acceleration[
    terms: Int = 22, width: Int = 1
](magnitudes: ImmSpan[Float64, _]) raises SeriesError -> Float64:
    """Estimate x0 - x1 + x2 - ... from exactly terms nonnegative magnitudes.

    Use 1 through 40 finite terms and width 1, 2, 4 or 8. Validate each
    input and report its first failing index. For best results supply a
    smooth decaying sequence. No convergence or error bound is inferred.
    Reject a nonfinite result after rescaling. Borrow without mutation
    and return an owned estimate. O(terms) work and static coefficients,
    O(width) temporary space, no dynamic allocation.
    """
    comptime assert (
        1 <= terms <= 40
    ), "Cohen acceleration requires 1 through 40 terms"
    comptime assert width in (1, 2, 4, 8), "Cohen width must be 1, 2, 4 or 8"
    var n = len(magnitudes)
    if n != terms:
        raise SeriesError.invalid_shape()
    var result = _dot[terms, width](magnitudes, 1)
    if not isfinite(result):
        # |weight| <= 1. Forty products reduced by 2^6 leave headroom
        # through cancellation, including when inputs are near max.
        result = _dot[terms, width](magnitudes, Float64(1) / 64) * 64
        if not isfinite(result):
            raise SeriesError.arithmetic_range(terms - 1)
    return result


def _columns[
    terms: Int, width: Int
](
    magnitudes: ImmSpan[Float64, _],
    start: Int,
    mut output: List[Float64],
    mut overflow: Int,
) raises SeriesError:
    comptime table = _weights[terms]()
    ref weights = global_constant[table]()
    comptime V = SIMD[.float64, width]
    var total = V(0)
    var carry = V(0)
    var bad = SIMD[.bool, width](fill=False)
    var columns = len(output)
    var src = magnitudes.unsafe_ptr()
    for i in range(terms):
        # SAFETY: the caller passes only complete groups within each row.
        var x = src.unsafe_load[width=width](i * columns + start)
        bad |= ~isfinite(x) | x.lt(0)
        total, carry = _compensated_add[width](total, carry, x * weights[i])
    if bad.reduce_or():
        # Visit once in memory order so the first invalid index is
        # independent of the order in which the groups were evaluated.
        for i in range(len(magnitudes)):
            _validate(magnitudes[i], i)
    var value = total + carry
    if not isfinite(value).reduce_and():
        # Retry only failed columns. Neighboring columns keep their own
        # unscaled arithmetic even if they contain subnormal magnitudes.
        comptime for lane in range(width):
            if not isfinite(value[lane]):
                var acc = _Compensated()
                for i in range(terms):
                    var x = magnitudes[i * columns + start + lane]
                    acc.add((x / 64) * weights[i])
                value[lane] = acc.value() * 64
                if not isfinite(value[lane]):
                    overflow = min(overflow, start + lane)
    # SAFETY: every lane lies within the output allocated by the caller.
    output.unsafe_ptr().unsafe_store[width=width](start, value)


def cohen_acceleration_columns[
    terms: Int = 22, width: Int = 1
](magnitudes: ImmSpan[Float64, _]) raises SeriesError -> List[Float64]:
    """Apply one Cohen transform to each column of a row-major table.

    Use 1 through 40 rows, width 1, 2, 4 or 8, and a whole number of
    columns. An empty span gives an empty result. Borrow without mutation
    and return one owned estimate per column with the same arithmetic as
    cohen_acceleration. Report the first invalid input in row-major
    order before reporting any arithmetic error, which refers to the last
    row's index of the first overflowing column. O(len(magnitudes)) work,
    O(width) scratch and O(terms) static coefficients.
    """
    comptime assert (
        1 <= terms <= 40
    ), "Cohen acceleration requires 1 through 40 terms"
    comptime assert width in (1, 2, 4, 8), "Cohen width must be 1, 2, 4 or 8"
    if len(magnitudes) % terms:
        raise SeriesError.invalid_shape()
    var columns = len(magnitudes) // terms
    var output = List[Float64](length=columns, fill=0)
    var overflow = columns
    var j = 0
    while j <= columns - width:
        _columns[terms, width](magnitudes, j, output, overflow)
        j += width
    comptime if width > 1:
        while j < columns:
            _columns[terms, 1](magnitudes, j, output, overflow)
            j += 1
    if overflow < columns:
        raise SeriesError.arithmetic_range((terms - 1) * columns + overflow)
    return output^
