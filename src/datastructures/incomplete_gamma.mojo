"""Regularized lower and upper incomplete gamma and their positive inverses."""

from std.collections import Array, ImmSpan
from std.math import (
    abs,
    erfc,
    exp,
    expm1,
    inf,
    isfinite,
    lgamma,
    log,
    log1p,
    sqrt,
)
from ._compensated import _LaneTotals
from ._gamma_density import _gamma_one, _gamma_normalizer, _scaled_gamma_power
from ._gaussian_coordinates import _jacobian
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
    _mills,
)
from ._special import SpecialFunctionError, _wide_exp


def _transition_coefficients() -> Array[Float64, 6 * 17]:
    # In Gaussian coordinates t^2/2=d-log(1+d), d=x/a-1,
    # the normalized integral has factor t/d=d'(t)-t. Strip
    # the constant and divide by t to obtain C0=1/d-1/t.
    var jac = _jacobian()
    var c = Array[Float64, 27](fill=0)
    for j in range(27):
        c[j] = jac[j + 1]
    c[0] -= 1
    var table = Array[Float64, 6 * 17](fill=0)
    for k in range(6):
        for j in range(17):
            table[k * 17 + j] = c[j]
        # Integration by parts gives Cnext=C'/t-c[1]/d, in
        # which the two apparent poles cancel coefficient by coefficient.
        var slope = c[1]
        for j in range(25 - 2 * k):
            c[j] = Float64(j + 2) * c[j + 2] - slope * (
                jac[j + 1] - Float64(j == 0)
            )
    return table^


def _transition[
    w: Int
](a: SIMD[.float64, w], d: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # a>=512, |d|<=1/4. Use the signed root even when d vanishes.
    comptime V = SIMD[.float64, w]
    comptime table = _transition_coefficients()
    var t = d * sqrt(2 * _log_deviation[w](d))
    var inv = V(1) / a
    var corr = V(0)
    comptime for k in range(5, -1, -1):
        comptime last = table[17 * k + 16]
        var c = V(last)
        comptime for j in range(15, -1, -1):
            comptime coefficient = table[17 * k + j]
            c = c.fma(t, V(coefficient))
        corr = corr.fma(inv, c)
    var root = sqrt(a)
    var z = abs(t) * root
    corr = d.lt(0).select(-corr, corr) / root
    var large = z.ge(8)
    var tail = V(0)
    if not large.reduce_and():
        var y = large.select(V(0), z)
        var gaussian = 0.5 * erfc(y * Float64(0.70710678118654752440))
        var density = Float64(0.39894228040143267794) * exp((-0.5 * y) * y)
        tail = log(corr.fma(density, gaussian))
    if large.reduce_or():
        var y = large.select(z, V(8))
        var ratio = _mills[w](y) + corr
        tail = large.select(
            (-0.5 * y) * y + (log(ratio) - Float64(0.91893853320467274178)),
            tail,
        )
    return tail


def _small[
    w: Int
](a: SIMD[.float64, w], x: SIMD[.float64, w], norm: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.bool, w]
]:
    # 0<a<=1, 0<x<=1. Integrate the power series for exp(-t).
    # P = x^a/Gamma(1+a) * (1+a*sum). Keep log(P)/a finite
    # when P rounds to one and Q is proportional to a.
    comptime V = SIMD[.float64, w]
    var total = _LaneTotals[w]()
    var term = V(1)
    for j in range(1, 22):
        var k = V(Float64(j))
        term *= (-x) / k
        total.add(term / (a + k))
        if abs(term).lt(1e-19).reduce_and():
            break
    var s = total.sums + total.carry
    var tiny = a.lt(1e-16)
    var normalizer = tiny.select(V(Float64(0.57721566490153286061)), -norm / a)
    var normalized = log(x) + normalizer + tiny.select(s, log1p(a * s) / a)
    var lower = a * normalized
    var use_upper = lower.gt(-0.25)
    var log_tail = lower
    if use_upper.reduce_or():
        var q = log(-expm1(lower))
        var under = abs(lower).lt(1e-300)
        if under.reduce_or():
            q = under.select(log(a) + log(-normalized), q)
        log_tail = use_upper.select(q, lower)
    return log_tail, ~use_upper


def _lower[
    w: Int
](
    a: SIMD[.float64, w],
    x: SIMD[.float64, w],
    power: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    # x<=a. Positive terms decrease and each next ratio is smaller.
    comptime V = SIMD[.float64, w]
    var total = _LaneTotals[w]()
    var term = V(1)
    total.add(term)
    for i in range(1, 4097):
        term *= x / (a + Float64(i))
        total.add(term)
        if term.lt(1e-18).reduce_and():
            return power + log(total.sums + total.carry) - log(a)
    _failed[w](term.ge(1e-18), base)
    return V(0)


def _upper[
    w: Int
](
    a: SIMD[.float64, w],
    x: SIMD[.float64, w],
    power: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    # x>=max(1,a). The denominator starts at x-a+1.
    # Lentz updates of the reciprocal, freezing converged lanes.
    comptime V = SIMD[.float64, w]
    var den = x - a + 1
    var d = V(1) / den
    var c = V(1e300)
    var value = d
    var active = SIMD[.bool, w](fill=True)
    var close = ~active
    for i in range(1, 4097):
        var n = V(Float64(i))
        var num = n * (a - n)
        den += 2
        d = V(1) / (num.fma(d, den))
        c = den + num / c
        var factor = d * c
        value = active.select(value * factor, value)
        var done = abs(factor - 1).le(4.5e-16)
        active &= ~(done & close) & num.ne(0)
        if not active.reduce_or():
            return power + log(value)
        close = done
    _failed[w](active, base)
    return V(0)


struct _Gamma(_TailLaw):
    comptime unit = False

    @staticmethod
    def prepare[
        w: Int
    ](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> _Shape[w]:
        comptime V = SIMD[.float64, w]
        var small = a.le(1)
        var left = V(0)
        if small.reduce_or():
            left = _gamma_one[w](small.select(a, V(1)))
        return {_gamma_normalizer[w](a), left, V(0)}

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
        var zero = x.eq(0)
        var z = zero.select(V(1), x)
        var power = _scaled_gamma_power[w](a, z, prepared.scale)
        var d = (z - a) / a
        var left = z.le(a)
        # Far outside the transition all representable target
        # probabilities are on the other side. For very small a the
        # lower series may still be near one, so handle that region first.
        var small = a.le(1) & z.le(1) & ~zero
        var transition = a.ge(512) & abs(d).le(0.25) & ~zero
        var extreme = power.lt(-1024) & ~small
        var ordinary = ~(zero | small | transition | extreme)
        var tail = V(-inf[.float64]())
        if small.reduce_or():
            var (s, is_left) = _small[w](
                small.select(a, V(1)), small.select(z, V(1)), prepared.left
            )
            left = small.select(is_left, left)
            tail = small.select(s, tail)
        if transition.reduce_or():
            var center = _transition[w](
                transition.select(a, V(512)), transition.select(d, V(0))
            )
            left = transition.select(d.lt(0), left)
            tail = transition.select(center, tail)
        var use = ordinary & left
        if use.reduce_or():
            var lower = _lower[w](
                use.select(a, V(1)), use.select(z, V(1)), power, base
            )
            tail = use.select(lower, tail)
        use = ordinary & ~left
        if use.reduce_or():
            var upper = _upper[w](
                use.select(a, V(1)), use.select(z, V(1)), power, base
            )
            tail = use.select(upper, tail)
        left = left | zero
        return {tail, left, power}

    @staticmethod
    def closed[
        w: Int, upper: Bool
    ](
        a: SIMD[.float64, w], b: SIMD[.float64, w], p: SIMD[.float64, w]
    ) -> Tuple[SIMD[.bool, w], SIMD[.float64, w]]:
        var exact = a.eq(1)
        if exact.reduce_or():
            comptime if upper:
                return exact, -log(p)
            else:
                return exact, -log1p(-p)
        return exact, p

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
        var z = _normal_seed[w](p)
        var one = V(1)
        var v = max(a, one)
        var root = one / sqrt(v)
        var shift = lower.select(-z, z) * root / 3
        var cubic = one + shift - root * root / 9
        var guess = v * cubic * cubic * cubic
        var small = a.le(1)
        var endpoint = small | (lower & cubic.lt(0.65))
        if endpoint.reduce_or():
            var u = endpoint.select(a, one)
            var gl = lgamma(u + one)
            if small.reduce_or():
                gl = small.select(prepared.left, gl)
            var log_p = lower.select(log(p), log1p(-p))
            var x = _wide_exp[w]((log_p + gl) / u)
            var far = small & ~lower & p.lt(a * 0.25)
            var t = log(a) - log(p)
            x = far.select(max(t - (one - a) * log(max(t, one)), one), x)
            guess = endpoint.select(x, guess)
        return guess


def gamma_tails(
    a: Float64, x: Float64
) raises SpecialFunctionError -> ProbabilityTails:
    """Regularized lower P(a,x) and upper Q(a,x) for finite a>0, x>=0.

    x=0 returns (0,1). Rounding can erase one side independently.
    Constant space, bounded series or fraction of at most 4096 steps.
    No mutation. Domain, finite argument and convergence errors are typed.
    """
    return _tails[_Gamma](a, a, x)


def gamma_p(a: Float64, x: Float64) raises SpecialFunctionError -> Float64:
    """Return gamma_tails(a,x).lower with the same domain and costs."""
    return gamma_tails(a, x).lower


def gamma_q(a: Float64, x: Float64) raises SpecialFunctionError -> Float64:
    """Return gamma_tails(a,x).upper with the same domain and costs."""
    return gamma_tails(a, x).upper


def gamma_tails_many[
    width: Int = 1
](
    a: ImmSpan[Float64, _], x: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[ProbabilityTails]:
    """Evaluate equal length inputs in order, widths 1, 2, 4 or 8.

    Borrow without mutation or retention. Empty gives an empty list.
    Shape errors precede value checks. O(1+n) time at the scalar caps,
    O(width) state and O(n) owned results.
    """
    return _tails_many[_Gamma, width](a, a, x)


def gamma_p_inv(a: Float64, p: Float64) raises SpecialFunctionError -> Float64:
    """Solve P(a,x)=p for finite a>0 and p in [0,1].

    Endpoints give 0 and positive infinity. A positive root can round
    to zero. At most 512 bounded tail evaluations, constant storage,
    no mutation. Report domain, nonfinite and convergence errors.
    """
    return _inverse[_Gamma, 1, False](a, a, p, 0)


def gamma_q_inv(a: Float64, q: Float64) raises SpecialFunctionError -> Float64:
    """Solve Q(a,x)=q with the same domain and costs as gamma_p_inv.

    Endpoints q=0 and q=1 give positive infinity and zero respectively.
    """
    return _inverse[_Gamma, 1, True](a, a, q, 0)


def gamma_inverse_many[
    width: Int = 1, upper: Bool = False
](
    a: ImmSpan[Float64, _], p: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Solve each lower (or upper) quantile on aligned logical positions.

    Same shape, widths, borrowing, empty case and storage as
    gamma_tails_many. O(1+n) time at the gamma_p_inv iteration caps.
    """
    return _inverse_many[_Gamma, width, upper](a, a, p)
