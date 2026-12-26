"""Bounded evaluation of number series and generalized continued fractions."""

from std.math import inf, isfinite
from std.memory import bitcast


union SeriesError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid options or an undefined arithmetic operation at a term index."""

    case invalid_budget()
    case invalid_tolerance()
    case invalid_shape()
    case nonfinite_initial()
    case negative_magnitude(Int)
    case nonfinite_term(Int)
    case arithmetic_range(Int)
    case singular_fraction(Int)


enum SeriesStatus(Equatable, ImplicitlyCopyable, Writable):
    """How the evaluation stopped. Neither status certifies a tail bound."""

    case tolerance_met
    case budget_exhausted


@fieldwise_init
struct SeriesResult(ImplicitlyCopyable):
    """An owned estimate, actual coefficient count and local stop indicator."""

    var value: Float64
    var terms: Int
    var indicator: Float64
    var status: SeriesStatus


def _options(
    max_terms: Int, relative: Float64, absolute: Float64
) raises SeriesError:
    if max_terms <= 0:
        raise SeriesError.invalid_budget()
    if not (
        isfinite(relative)
        and isfinite(absolute)
        and relative >= 0
        and absolute >= 0
    ):
        raise SeriesError.invalid_tolerance()


def _met(
    value: Float64, indicator: Float64, relative: Float64, absolute: Float64
) -> Bool:
    return (
        (relative > 0 or absolute > 0)
        and isfinite(indicator)
        and indicator <= absolute + relative * abs(value)
    )


comptime _Pair = SIMD[DType.float64, 2]


def _factor(peak: Float64) -> Float64:
    # Normalize both pairs by the same positive power of two. For normal
    # peak values this maps the largest component to [1/4, 1/2).
    var e = Int((bitcast[.uint64](peak) >> 52) & 2047)
    if e <= 2043:
        return bitcast[.float64](UInt64(2044 - e) << 52)
    # A finite peak at the top three exponents needs a subnormal factor.
    return bitcast[.float64](UInt64(1) << UInt64(2095 - e))


def _advance[
    width: Int
](
    var old: _Pair,
    var last: _Pair,
    a: Float64,
    b: Float64,
    i: Int,
) raises SeriesError -> Tuple[_Pair, _Pair]:
    var peak = max(abs(old).reduce_max(), abs(last).reduce_max())
    if peak > 1e140 or peak < 1e-140 or max(abs(a), abs(b)) > 1e140:
        var scale = _Pair(_factor(peak))
        var previous = old * scale
        var current = last * scale
        if (
            (old.ne(0) & previous.eq(0)) | (last.ne(0) & current.eq(0))
        ).reduce_or():
            raise SeriesError.arithmetic_range(i)
        old = previous
        last = current
    var next = _Pair(0)
    comptime if width == 2:
        next = _Pair(b) * last + _Pair(a) * old
    else:
        comptime for lane in range(2):
            next[lane] = b * last[lane] + a * old[lane]
    if not isfinite(next).reduce_and():
        raise SeriesError.arithmetic_range(i)
    if next.eq(0).reduce_and():
        raise SeriesError.singular_fraction(i)
    return last, next


def _fraction[
    reciprocal: Bool, width: Int
](
    coefficient: Some[def(Int) -> Tuple[Float64, Float64]],
    max_terms: Int,
    relative: Float64,
    absolute: Float64,
) raises SeriesError -> SeriesResult:
    comptime assert width == 1 or width == 2, "fraction width must be 1 or 2"
    _options(max_terms, relative, absolute)
    var a0, b0 = coefficient(0)
    if not (isfinite(a0) and isfinite(b0)):
        raise SeriesError.nonfinite_term(0)
    var old = _Pair(1, 0)
    var last = _Pair(b0, 1)
    comptime if reciprocal:
        old = _Pair(0, 1)
        last = _Pair(a0, b0)
        if last.eq(0).reduce_and():
            raise SeriesError.singular_fraction(0)
    var adaptive = relative > 0 or absolute > 0
    var value = Float64(0)
    var valid = False
    var change = inf[DType.float64]()
    for i in range(max_terms):
        if i:
            var a, b = coefficient(i)
            if not (isfinite(a) and isfinite(b)):
                raise SeriesError.nonfinite_term(i)
            old, last = _advance[width](old, last, a, b, i)
        # A fixed truncation uses only the last two estimates to report
        # its value and change. All pair and input checks still run.
        if not adaptive and i < max_terms - 2:
            continue
        change = inf[DType.float64]()
        if last[1] == 0:
            valid = False
            continue
        var current = last[0] / last[1]
        if not isfinite(current) or (current == 0 and last[0] != 0):
            valid = False
            continue
        if valid:
            change = abs(current - value)
        value = current
        valid = True
        if _met(value, change, relative, absolute):
            return SeriesResult(value, i + 1, change, .tolerance_met)
    if last[1] == 0:
        raise SeriesError.singular_fraction(max_terms - 1)
    if not valid:
        raise SeriesError.arithmetic_range(max_terms - 1)
    return SeriesResult(value, max_terms, change, .budget_exhausted)


def continued_fraction_b[
    width: Int = 1
](
    coefficient: Some[def(Int) -> Tuple[Float64, Float64]],
    max_terms: Int,
    relative: Float64 = 1e-14,
    absolute: Float64 = 0,
) raises SeriesError -> SeriesResult:
    """Estimate b₀ + a₁/(b₁ + a₂/(b₂ + ...)).

    Borrow the callback and request finite (aᵢ,bᵢ) once per index
    from zero, at most max_terms times. Ignore a₀ after validation.
    Require positive budget and finite nonnegative tolerances. Stop on
    absolute change <= absolute + relative*abs(value). Two zero tolerances
    force full truncation. Return an owned estimate. A final pole, collapsed
    pair or unrepresentable result raises. O(max_terms) fixed-cost steps,
    O(1) scratch. Width 2 pairs numerator and denominator updates.
    """
    return _fraction[False, width](coefficient, max_terms, relative, absolute)


def continued_fraction_a[
    width: Int = 1
](
    coefficient: Some[def(Int) -> Tuple[Float64, Float64]],
    max_terms: Int,
    relative: Float64 = 1e-14,
    absolute: Float64 = 0,
) raises SeriesError -> SeriesResult:
    """Estimate a₀/(b₀ + a₁/(b₁ + ...)) with continued_fraction_b's rules.

    Scale and stop on convergents of this expression directly. Both
    tolerances zero request exactly max_terms coefficients unless a
    typed error intervenes. Require positive budget. Borrow the callback,
    return owned state. O(max_terms) steps and O(1) scratch.
    """
    return _fraction[True, width](coefficient, max_terms, relative, absolute)
