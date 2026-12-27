"""Regularized lower and upper incomplete beta and unit-interval inverses."""

from std.builtin.globals import global_constant
from std.collections import Array, ImmSpan
from std.math import abs, exp, expm1, inf, lgamma, log, log1p, sqrt
from ._compensated import _LaneTotals
from ._gamma_density import _gamma_one
from ._probability import (
    ProbabilityTails,
    _TailLaw,
    _Shape,
    _TailGroup,
    _tails,
    _tails_many,
    _inverse,
    _inverse_many,
    _failed,
    _normal_seed,
    _log_deviation,
)
from ._special import SpecialFunctionError, _stirling_correction, _wide_exp
from .gamma_functions import _log_difference
from .quadrature import _gauss_table


def _offset[
    w: Int
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    x: SIMD[.float64, w],
    y: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # a*(1-x)-b*x. Work from the smaller of x and 1-x, retaining
    # both the low part of the multiplication and the displacement
    # of the other endpoint even if 1-x rounds to 1.
    var left = x.le(0.5)
    var s = left.select(a, b)
    var t = left.select(b, a)
    var z = left.select(x, y)
    var u = t * z
    var e = (-s).fma(z, s - u) - t.fma(z, -u)
    return left.select(e, -e)


def _small_norm[
    w: Int
](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # log(a B(a,b)) for a<=1. Shift b to b+1, so that
    # the ratio b/(a+b) can be kept as a separate log1p term.
    comptime V = SIMD[.float64, w]
    var t = b + 1
    var ratio = a.le(b)
    var scale = log1p(min(a, b) / max(a, b))
    if not ratio.reduce_and():
        scale = ratio.select(scale, scale + (log(a) - log(b)))
    return scale + (_gamma_one[w](a) + _log_difference[w](t, a, t + a))


def _series_shape[
    w: Int
](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # Keep the numerator of the small-tail ratio normal before
    # scaling back by the true shape at the end of the series.
    return (a.lt(1e-295) & b.gt(1e-24)).select(SIMD[.float64, w](1e-240), a)


def _deviation[
    w: Int
](
    r: SIMD[.float64, w],
    x: SIMD[.float64, w],
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # a*(log(1+r)-r), r=x/(a/(a+b))-1. Reconstruct the ratio
    # when forming 1+r would lose a small coordinate.
    comptime V = SIMD[.float64, w]
    var near = abs(r).le(0.25)
    var value = V(0)
    if near.reduce_or():
        var z = near.select(r, V(0))
        value = (-a * z) * (z * _log_deviation[w](z))
    if not near.reduce_and():
        var small = r.lt(-0.5)
        var v = log1p(small.select(V(0), r))
        if small.reduce_or():
            v = small.select(log(x + (b * x) / a), v)
        value = near.select(value, a * (v - r))
    return value


def _power[
    w: Int
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    x: SIMD[.float64, w],
    y: SIMD[.float64, w],
    delta: SIMD[.float64, w],
    norm: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # log(x^a*(1-x)^b/B(a,b)). Use both original coordinates.
    comptime V = SIMD[.float64, w]
    var simple = min(a, b).lt(8)
    var value = V(0)
    if simple.reduce_or():
        var lx = x.le(0.5).select(log(x), log1p(-y))
        var ly = x.le(0.5).select(log1p(-x), log(y))
        var u = simple.select(a, V(1))
        var v = simple.select(b, V(1))
        value = u * lx + v * ly - norm
    if not simple.reduce_and():
        var u = simple.select(V(8), a)
        var v = simple.select(V(8), b)
        var d = simple.select(V(0), delta)
        var tail = _deviation[w](-d / u, x, u, v) + _deviation[w](
            d / v, y, v, u
        )
        value = simple.select(value, norm + tail)
    return value


def _beta_series[
    w: Int
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    x: SIMD[.float64, w],
    base: Int,
    norm: SIMD[.float64, w],
) raises SpecialFunctionError -> Tuple[SIMD[.float64, w], SIMD[.bool, w]]:
    # x <= (a+1)/(a+b+2), a<=1. Integrate the binomial series
    # for (1-t)^(b-1). The order-zero term is exactly one after
    # scaling by a. Factor out a to retain a tiny complementary tail.
    comptime V = SIMD[.float64, w]
    var term = V(1)
    var sum = _LaneTotals[w]()
    var u = _series_shape[w](a, b)
    for i in range(1, 257):
        var n = V(Float64(i))
        term *= ((n - b) * x) / n
        var next = term / (u + n)
        sum.add(next)
        if abs(next).lt(1e-19).reduce_and():
            break
        if i == 256:
            _failed[w](abs(next).ge(1e-19), base)
    var s = sum.sums + sum.carry
    var value = u * log(x) - norm + log1p(u * s)
    var opposite = value.gt(-0.25)
    var tail = value
    if opposite.reduce_or():
        var log_q = log(-expm1(value))
        var tiny = u.ne(a)
        if tiny.reduce_or():
            log_q = tiny.select(log(a) + log(-value / u), log_q)
        tail = opposite.select(log_q, value)
    return tail, opposite


def _fraction[
    w: Int
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    x: SIMD[.float64, w],
    delta: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    # Continued fraction denominator x^a y^b / B_x(a,b).
    # In the oriented region a>1 and delta+1 is positive.
    # Multiply by x early to avoid forming a+b or b^2.
    comptime V = SIMD[.float64, w]
    var offset = delta + 1
    var c = (a / (a + 1)) * offset
    var d = V(0)
    var f = c
    var active = SIMD[.bool, w](fill=True)
    var close = ~active
    for i in range(1, 8193):
        var n = V(Float64(i))
        var t = a + Float64(2 * i - 1)
        var v = (b - n) * x
        var q = n * v / t
        var num = (q * (a + Float64(i - 1))) * (
            ((a + Float64(i - 1)) * x + b * x) / t
        )
        var den = n + q + ((a + n) / (t + 2)) * (offset + n * (V(2) - x))
        d = V(1) / num.fma(d, den)
        c = den + num / c
        var z = c * d
        f = active.select(f * z, f)
        var done = abs(z - 1).le(4.5e-16)
        active &= ~(done & close) & num.ne(0)
        if not active.reduce_or():
            return f
        close = done
    _failed[w](active, base)
    return f


def _large[
    w: Int
](
    a: SIMD[.float64, w],
    b: SIMD[.float64, w],
    x: SIMD[.float64, w],
    y: SIMD[.float64, w],
    delta: SIMD[.float64, w],
    power: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # Both shapes >= 10^6 and the log density is still relevant.
    # Integrate outwards from logit(x) in scaled increments r=h*s.
    # Let g(r)=x*exp(r)/(y+x*exp(r)). The derivative of the log
    # integrand is a-(a+b)g(r), and g'=g(1-g). Form the first
    # Taylor coefficients of (g(r)-x)/(xy) once per group.
    comptime V = SIMD[.float64, w]
    var s = sqrt(V(1) / a + V(1) / b)
    var slope = abs(delta) * s
    var limit = 100 / (sqrt(slope.fma(slope, V(100))) + slope)
    var direction = delta.ge(0).select(-s, s)
    var xy = x * y
    var scale = ((a * xy + b * xy) * s) * s
    var c = Array[V, 11](fill=V(0))
    c[1] = V(1)
    for k in range(1, 10):
        var sum = V(0)
        for j in range(1, k):
            sum = c[j].fma(c[k - j], sum)
        c[k + 1] = ((y - x) * c[k] - xy * sum) / Float64(k + 1)
    for j in range(1, 11):
        c[j] /= Float64(j + 1)
    comptime rule = _gauss_table[32]()
    ref nodes = global_constant[rule]()
    var area = _LaneTotals[w]()
    for j in range(32):
        var h = limit * (0.5 * (nodes[j] + 1))
        var r = h * direction
        var poly = c[10]
        comptime for k in range(9, 0, -1):
            poly = poly.fma(r, c[k])
        var density = exp((-slope - h * scale * poly) * h)
        area.add(density * nodes[j + 32])
    return power + log(s) + log((area.sums + area.carry) * limit * 0.5)


struct _Beta(_TailLaw):
    comptime unit = True

    @staticmethod
    def prepare[
        w: Int
    ](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> _Shape[w]:
        comptime V = SIMD[.float64, w]
        var lo = min(a, b)
        var hi = max(a, b)
        var simple = lo.lt(8)
        var left = V(0)
        var right = V(0)
        var scale = V(0)
        if simple.reduce_or():
            var small = lo.le(1)
            if small.reduce_or():
                var z = small.select(lo, V(1))
                var bottom = _small_norm[w](_series_shape[w](z, hi), hi)
                # If both shapes are small, either side can use the
                # binomial series during the same solve.
                var top = V(0)
                if hi.le(1).reduce_or():
                    top = _small_norm[w](min(hi, V(1)), z)
                left = a.le(b).select(bottom, top)
                right = a.le(b).select(top, bottom)
                scale = bottom - log(z)
            if (simple & ~small).reduce_or():
                var u = simple.select(lo, V(2))
                var v = simple.select(hi, V(2))
                scale = small.select(
                    scale, lgamma(u) + _log_difference[w](v, u, v + u)
                )
            if simple.reduce_and():
                return {scale, left, right}
        var u = simple.select(V(8), a)
        var v = simple.select(V(8), b)
        var z = min(u, v)
        var ratio = z / max(u, v)
        var norm = 0.5 * (log(z) - log1p(ratio)) - Float64(
            0.91893853320467274178
        )
        norm += _stirling_correction[w]((V(1) / max(u, v)) / (V(1) + ratio))
        norm -= _stirling_correction[w](V(1) / u) + _stirling_correction[w](
            V(1) / v
        )
        return {simple.select(scale, norm), left, right}

    @staticmethod
    def evaluate[
        w: Int
    ](
        a: SIMD[.float64, w],
        b: SIMD[.float64, w],
        x: SIMD[.float64, w],
        base: Int,
        prepared: _Shape[w],
    ) raises SpecialFunctionError -> _TailGroup[w]:
        comptime V = SIMD[.float64, w]
        var edge = x.eq(0) | x.eq(1)
        var z = edge.select(V(0.5), x)
        var y = V(1) - z
        var d = _offset[w](a, b, z, y)
        return _Beta._at[w](a, b, x, d, base, prepared)

    @staticmethod
    def _at[
        w: Int
    ](
        a: SIMD[.float64, w],
        b: SIMD[.float64, w],
        x: SIMD[.float64, w],
        d: SIMD[.float64, w],
        base: Int,
        prepared: _Shape[w],
    ) raises SpecialFunctionError -> _TailGroup[w]:
        # A transformed variate may supply a more accurate displacement
        # from the mean than the rounded unit coordinate can retain.
        comptime V = SIMD[.float64, w]
        var edge = x.eq(0) | x.eq(1)
        var z = edge.select(V(0.5), x)
        var y = 1 - z
        var power = _power[w](a, b, z, y, d, prepared.scale)
        var lower = d.ge(2 * z - 1)
        var u = lower.select(a, b)
        var v = lower.select(b, a)
        var t = lower.select(z, y)
        var ordinary = ~edge & power.ge(-1024)
        var large = min(a, b).ge(1e6) & ordinary
        var series = u.le(1) & ordinary
        var use = ordinary & ~(large | series)
        var result = V(-inf[.float64]())
        if series.reduce_or():
            var (q, opposite) = _beta_series[w](
                series.select(u, V(1)),
                series.select(v, V(1)),
                series.select(t, V(0.25)),
                base,
                lower.select(prepared.left, prepared.right),
            )
            result = series.select(q, result)
            lower ^= series & opposite
        if use.reduce_or():
            var f = _fraction[w](
                use.select(u, V(2)),
                use.select(v, V(1)),
                use.select(t, V(0.25)),
                use.select(lower.select(d, -d), V(1.25)),
                base,
            )
            result = use.select(power - log(f), result)
        if large.reduce_or():
            var coord = large.select(z, V(0.5))
            var value = _large[w](
                large.select(a, V(1e6)),
                large.select(b, V(1e6)),
                coord,
                V(1) - coord,
                large.select(d, V(0)),
                power,
            )
            lower = large.select(d.ge(0), lower)
            result = large.select(value, result)
        lower = edge.select(x.eq(0), lower)
        # A supplied displacement can distinguish unrounded shapes.
        result = (a.eq(b) & x.eq(0.5) & d.eq(0)).select(
            V(-Float64(0.69314718055994530942)), result
        )
        return {result, lower, power}

    @staticmethod
    def closed[
        w: Int, upper: Bool
    ](
        a: SIMD[.float64, w], b: SIMD[.float64, w], p: SIMD[.float64, w]
    ) -> Tuple[SIMD[.bool, w], SIMD[.float64, w]]:
        # A unit shape reduces the tail to a power. Square and
        # square root preserve exact dyadic midpoints before reflection.
        comptime V = SIMD[.float64, w]
        var power = a.eq(1) | b.eq(1)
        var middle = a.eq(b) & p.eq(0.5)
        var ans = V(0.5)
        if power.reduce_or():
            var flip = a.eq(1) & b.ne(1)
            var k = flip.select(b, a)
            var invert = ~flip if upper else flip
            var raw = invert.select(V(1) - p, p)
            var l = invert.select(log1p(-p), log(p)) / k
            var root = _wide_exp[w](l)
            root = k.eq(0.5).select(raw * raw, root)
            root = k.eq(2).select(sqrt(raw), root)
            ans = flip.select(V(1) - root, root)
            # For a large second shape the root can round to one
            # even if the input probability is far below one half.
            ans = (flip & l.gt(-0.5)).select(-expm1(l), ans)
            ans = (~flip & invert & p.lt(0.5)).select(_wide_exp[w](l), ans)
            ans = k.eq(1).select(raw, ans)
        return power | middle, middle.select(V(0.5), ans)

    @staticmethod
    def estimate[
        w: Int
    ](
        a: SIMD[.float64, w],
        b: SIMD[.float64, w],
        p: SIMD[.float64, w],
        lower: SIMD[.bool, w],
        prepared: _Shape[w],
    ) -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var one = V(1)
        var small = min(a, b).lt(8)
        var guess = V(0.5)
        var extreme = p.lt(0.005) | min(a, b).lt(1)
        var series = small & extreme
        if series.reduce_or():
            var u = series.select(a, one)
            var v = series.select(b, one)
            var norm = prepared.scale
            # Approximate the density by a single power at each endpoint.
            var log_p = lower.select(log(p), log1p(-p))
            var log_q = lower.select(log1p(-p), log(p))
            var left = (log_p + log(u) + norm) / u
            var right = (log_q + log(v) + norm) / v
            var l = _wide_exp[w](min(left, V(0)))
            var r = _wide_exp[w](min(right, V(0)))
            guess = left.lt(right).select(l, one - r)
        if not series.reduce_and():
            var u = series.select(V(8), a)
            var v = series.select(V(8), b)
            var z = _normal_seed[w](p)
            # Expand the logit about log(a/b). The mean shift is
            # (1/b - 1/a)/2. The first skew correction adds
            # (z^2 - 1)*(1/b - 1/a)/6. Both are only seed terms.
            var t = (
                log(v)
                - log(u)
                + lower.select(z, -z) * sqrt(one / u + one / v)
                + (one / u - one / v) * (z * z + 2) / 6
            )
            var x = one / (one + _wide_exp[w](t))
            # When the left endpoint dominates, the first binomial
            # term is a better seed than an extrapolated normal tail.
            var endpoint = ~small & lower & extreme & (x * v).lt(u * 0.25)
            if endpoint.reduce_or():
                var l = (
                    -log1p(v / u)
                    + (log(p) + log(u) - prepared.scale - v * log1p(u / v)) / u
                )
                x = endpoint.select(_wide_exp[w](min(l, V(0))), x)
            guess = series.select(guess, x)
        return guess


def beta_tails(
    a: Float64, b: Float64, x: Float64
) raises SpecialFunctionError -> ProbabilityTails:
    """Return regularized I_x(a,b) and its complement.

    Require finite a,b>0 and x in [0,1]. x=0 gives (0,1), x=1
    gives (1,0). Tiny tails may round to zero. Constant space and
    bounded work, including at most 8192 continued fraction terms.
    No mutation. Domain, finite argument and convergence errors are typed.
    """
    return _tails[_Beta](a, b, x)


def ibeta(
    a: Float64, b: Float64, x: Float64
) raises SpecialFunctionError -> Float64:
    """Return beta_tails(a,b,x).lower with the same domain and costs."""
    return beta_tails(a, b, x).lower


def ibetac(
    a: Float64, b: Float64, x: Float64
) raises SpecialFunctionError -> Float64:
    """Return beta_tails(a,b,x).upper with the same domain and costs."""
    return beta_tails(a, b, x).upper


def beta_tails_many[
    width: Int = 1
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], x: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[ProbabilityTails]:
    """Evaluate equal length spans with width 1, 2, 4 or 8.

    Borrow without mutation or retention. Empty gives an empty list.
    Check shape before values. O(1+n) time at the scalar caps,
    O(width) state and O(n) owned results.
    """
    return _tails_many[_Beta, width](a, b, x)


def ibeta_inv(
    a: Float64, b: Float64, p: Float64
) raises SpecialFunctionError -> Float64:
    """Solve I_x(a,b)=p for finite a,b>0 and p in [0,1].

    Endpoints give 0 and 1. Interior quantiles can round to endpoints.
    No mutation. At most 513 bounded evaluations and constant storage.
    Report domain, nonfinite and convergence errors.
    """
    return _inverse[_Beta, 1, False](a, b, p, 0)


def ibetac_inv(
    a: Float64, b: Float64, q: Float64
) raises SpecialFunctionError -> Float64:
    """Solve 1-I_x(a,b)=q with the same domain and costs as ibeta_inv.

    Endpoints q=0 and q=1 give one and zero respectively.
    """
    return _inverse[_Beta, 1, True](a, b, q, 0)


def beta_inverse_many[
    width: Int = 1, upper: Bool = False
](
    a: ImmSpan[Float64, _], b: ImmSpan[Float64, _], p: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Evaluate lower (or upper) quantiles on equal length spans.

    Same shape, widths, borrowing, empty case and storage as
    beta_tails_many. O(1+n) time at the ibeta_inv iteration caps.
    """
    return _inverse_many[_Beta, width, upper](a, b, p)
