"""Real Riemann zeta by Euler–Maclaurin summation and reflection."""

from std.collections import Array, ImmSpan
from std.math import abs, copysign, exp, floor, inf, isfinite, log, pi, sin
from ._binary_scale import _rescale
from ._float_pair import _FloatPair
from ._pi_reduce import _pi_part, _half_cell
from ._special import (
    _bernoulli,
    _check_real,
    _special_values,
    _wide_exp,
)
from ._special import SpecialFunctionError
from .gamma_functions import _positive_log, _log_gamma_part
from .series_sum import CompensatedSeries, SeriesAccumulator


def _coefficient[k: Int]() -> Float64:
    # B_2k / ((2k)! 10^(2k-1))
    var c = _bernoulli[k]()
    for i in range(2, 2 * k + 1):
        c /= Float64(10 * i)
    return c


def _continued[
    w: Int, P: SeriesAccumulator
](s: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    # The sum after the first term is at most 2^-s*(1+2/(s-1))
    # for s>1. At s>=54 this is below half a step at 1.
    var need = s.lt(54)
    if not need.reduce_or():
        return V(1)
    var x = need.select(s, V(2))
    var t = x - 1
    if abs(t).lt(1e-8).reduce_and():
        return V(1) / t + Float64(0.57721566490153286)
    # The numbers 1..10 factor over 2,3,5,7. Generate their
    # powers with four exponentials and reuse them in the tail.
    var a = exp(-x * Float64(0.69314718055994530942))
    var b = exp(-x * Float64(1.0986122886681096914))
    var c = exp(-x * Float64(1.6094379124341003746))
    var d = exp(-x * Float64(1.9459101490553133051))
    var a2 = a * a
    var terms: Array[V, 4] = [a + b, a2 + c, a * b + d, a * a2 + b * b]
    var sum = V(1)
    var carry = V(0)
    comptime for j in range(4):
        sum, carry = P.add[w](sum, carry, terms[j])
    # Factor out 10^-s and evaluate the rising factorials from
    # the last term inward. The input excludes the pole at one.
    var p = V(_coefficient[10]())
    comptime for j in range(9, 0, -1):
        var pair = (x + Float64(2 * j - 1)) * (x + Float64(2 * j))
        p = p.fma(pair, V(_coefficient[j]()))
    var tail = (a * c) * (V(10) / t + x.fma(p, V(0.5)))
    sum, carry = P.add[w](sum, carry, tail)
    var y = sum + carry
    # Avoid cancellation and preserve the residue in small
    # neighborhoods of 0 and 1.
    y = abs(t).lt(1e-8).select(V(1) / t + Float64(0.57721566490153286), y)
    y = (
        abs(x)
        .lt(1e-9)
        .select(x.fma(V(Float64(-0.91893853320467274)), V(-0.5)), y)
    )
    return need.select(y, V(1))


@inline(.never)
def _edge(s: Float64, wave: Float64) -> Float64:
    # Near overflow 1-s>250 and zeta(1-s) differs from 1 by
    # less than 2^-249. Form log(abs(zeta(s))/2^1024) with a
    # second limb. _log_gamma_part omits (log(2*pi)-1)/2.
    comptime F = _FloatPair
    var q = F(1) - F(s)
    var lp = F(1.83787706640934548356, -7.756588316134483e-17)
    var r = (
        _log_gamma_part(q)
        - F(0.5)
        + (F(0.5) - q) * lp
        + F(abs(wave)).log()
        - F(1023) * F.ln_two()
    ).hi
    return _rescale(1 + r.fma(0.5 * r, r), 1024)


def _zeta[
    P: SeriesAccumulator, w: Int
](s: SIMD[.float64, w], base: Int) raises SpecialFunctionError -> SIMD[
    .float64, w
]:
    comptime V = SIMD[.float64, w]
    var valid = isfinite(s) & s.ne(1)
    var x = valid.select(s, V(2))
    var negative = x.lt(-0.25)
    var t = 0.5 * x
    var zero = negative & t.eq(floor(t))
    # At and beyond 300 in magnitude, every nonzero negative
    # binary64 argument remaining after the trivial zeros overflows.
    var huge = x.lt(-300) & ~zero
    var reflect = negative & ~zero & ~huge
    var q = reflect.select(V(1) - x, V(2))
    var z = _continued[w, P](negative.select(q, x))
    if reflect.reduce_or():
        var (r, sign) = _pi_part[w](reflect.select(t, V(0.5)))
        var wave = sign * _half_cell[w](r)[0]
        var a = _positive_log[w](q)
        var exponent = q.fma(V(Float64(-1.83787706640934548356)), a) + log(
            (2 * abs(wave)) * reflect.select(z, V(1))
        )
        var magnitude = _wide_exp[w](exponent)
        var close = abs(exponent - Float64(709.782712893384)).lt(1e-9)
        if close.reduce_or():
            for j in range(w):
                if close[j]:
                    magnitude[j] = _edge(x[j], wave[j])
        z = reflect.select(copysign(magnitude, wave), z)
    z = zero.select(V(0), z)
    z = huge.select(V(inf[.float64]()), z)
    _check_real[w](s, valid, z, base)
    return z


def riemann_zeta[
    P: SeriesAccumulator = CompensatedSeries
](s: Float64) raises SpecialFunctionError -> Float64:
    """Return real zeta(s) for finite s except the pole at one.

    Negative even integers yield exact zero. Raise overflow for an
    unrepresentable result. P sums the finite Dirichlet prefix and the
    Euler–Maclaurin tail. Bounded work and space, no mutation.
    """
    return _zeta[P, 1](s, 0)


def riemann_zeta_many[
    width: Int = 1, P: SeriesAccumulator = CompensatedSeries
](s: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply riemann_zeta[P] in order using width 1, 2, 4 or 8.

    Borrow without mutation or retention. Empty gives an empty list.
    Return owned output or fail at the first invalid index. O(n+1)
    work and output with O(width) temporary values.
    """
    return _special_values[width](s, _zeta[P, width])
