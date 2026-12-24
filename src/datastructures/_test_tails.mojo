"""Direct probability tails used by Student and portmanteau tests."""

from std.math import atan, exp, isfinite, lgamma, log, log1p, sqrt
from .series import continued_fraction_b, SeriesStatus
from ._compensated import _Compensated
from ._inference import _normal_p
from .statistics import StatisticsError


def _probability_exp(x: Float64) -> Float64:
    # The pinned exp kernel can flush a subnormal result to zero.
    # Split the exponent so only the last multiplication can underflow.
    if x < -700:
        if x < -746:
            return 0
        var root = exp(0.5 * x)
        return root * root
    return exp(x)


def _log_half_ratio(x: Float64) -> Float64:
    # log(Gamma(x+1/2)/Gamma(x)). The Stirling difference has only
    # odd inverse powers. At x >= 32 the next term is below 2e-19.
    if x < 32:
        return lgamma(x + 0.5) - lgamma(x)
    var z = 1 / x
    var u = z * z
    var c = -Float64(31) / 18432
    c = c.fma(u, Float64(17) / 14336)
    c = c.fma(u, -Float64(1) / 640)
    c = c.fma(u, Float64(1) / 192)
    c = c.fma(u, -Float64(1) / 8)
    return c.fma(z, 0.5 * log(x))


def _beta_denominator(
    a: Float64, b: Float64, x: Float64, y: Float64
) raises StatisticsError -> Float64:
    # Continued fraction for x^a y^b / B_x(a,b). Keeping y = 1-x
    # independently is important when x rounds to one.
    var offset = a * y - b * x + 1

    def coefficient(i: Int) {a, b, x, offset} -> Tuple[Float64, Float64]:
        if i == 0:
            return 0, a * offset / (a + 1)
        var k = Float64(i)
        var d = a + 2 * k - 1
        var f = (b - k) * x
        var t = k * f / d
        var numerator = t * (a + k - 1) * ((a + b + k - 1) * x / d)
        var denominator = k + t + (a + k) * (offset + k * (2 - x)) / (d + 2)
        return numerator, denominator

    try:
        var cf = continued_fraction_b[2](coefficient, 2048, 1e-15)
        if cf.status == SeriesStatus.tolerance_met and cf.value > 0:
            return cf.value
    except:
        raise StatisticsError.convergence_failure
    raise StatisticsError.convergence_failure


def _student_both(t: Float64, df: Float64) raises StatisticsError -> Float64:
    # Twice the smaller tail for a nonnegative argument. Use
    # x=df/(df+t²), y=t²/(df+t²) without ever squaring a large t.
    if t == 0:
        return 1
    if not isfinite(t):
        return 0
    if df == 1:
        return Float64(0.636619772367581343075535) * atan(1 / t)
    var a = df * 0.5
    var r = t / sqrt(df)
    if r == 0:
        return 1
    var x: Float64
    var y: Float64
    var front = _log_half_ratio(a) - Float64(0.572364942924700087071714)
    if r <= 1:
        var u = r * r
        x = 1 / (1 + u)
        y = u * x
        front += log(r) - (a + 0.5) * log1p(u)
    else:
        var inv = 1 / r
        var u = inv * inv
        y = 1 / (1 + u)
        x = u * y
        front -= df * log(r) + (a + 0.5) * log1p(u)
    if (a + 1) * y >= 1.5 * x:
        var fraction = _beta_denominator(a, 0.5, x, y)
        return min(Float64(1), _probability_exp(front - log(fraction)))
    var fraction = _beta_denominator(0.5, a, y, x)
    return max(Float64(0), 1 - exp(front - log(fraction)))


def _log_gamma_power(a: Float64, x: Float64) -> Float64:
    # log(x^a exp(-x) / Gamma(a)). Both arguments are positive.
    if a < 32:
        return a * log(x) - x - lgamma(a)
    var z = 1 / a
    var u = z * z
    var c = Float64(1) / 1188
    c = c.fma(u, -Float64(1) / 1680)
    c = c.fma(u, Float64(1) / 1260)
    c = c.fma(u, -Float64(1) / 360)
    c = c.fma(u, Float64(1) / 12)
    var center = 0.5 * log(a) - Float64(0.91893853320467274178) - z * c
    var d = (x - a) / a
    if abs(d) < 0.125:
        # log1p(d)-d starts in degree two. Keep the small difference
        # when a is large and x is near the mode.
        var f = -Float64(1) / 20
        comptime for j in range(19, 1, -1):
            f = f.fma(d, Float64(1 if j % 2 else -1) / Float64(j))
        return center + (a * d) * (d * f)
    if d < -0.5:
        return center + a * (log(x) - log(a)) - (x - a)
    return center + a * (log1p(d) - d)


def _chi_upper(q: Float64, df: Int) raises StatisticsError -> Float64:
    # Upper regularized gamma at (df/2, q/2), integer df >= 1.
    if q == 0:
        return 1
    if df == 1:
        return _normal_p(sqrt(q), .two_sided)
    var x = q * 0.5
    if df == 2:
        return _probability_exp(-x)
    var a = Float64(df) * 0.5
    var power = _log_gamma_power(a, x)
    var sum = _Compensated()
    var term = Float64(1)
    sum.add(term)
    if x < a:
        # Lower series. Successive ratios are below one, then below
        # 1/2 once j >= a. The upper probability is away from zero.
        for j in range(1, df // 2 + 128):
            term *= x / (a + Float64(j))
            sum.add(term)
            if term < 1e-17:
                return max(Float64(0), 1 - exp(power + log(sum.value() / a)))
        raise StatisticsError.convergence_failure
    # Sum downwards from the largest recurrence term. Even df ends
    # with exp(-x), odd df needs the remaining half-integer base.
    for j in range(1, df // 2):
        term *= (a - Float64(j)) / x
        sum.add(term)
        if term < 1e-17:
            break
    var p = _probability_exp(power + log(sum.value()) - log(x))
    if df % 2:
        p += _normal_p(sqrt(q), .two_sided)
    return min(Float64(1), p)
