"""Rare large negative Airy arguments, with the phase reduced before rounding."""

from std.math import frexp, ldexp, round, sqrt
from ._root_dyadic import _Dyadic
from ._pi_reduce import _half_cell


def _inverse_three_pi() -> _Dyadic:
    # First 27 base-2^64 fractional digits of 1/(3*pi), low first.
    # Generate at 30-word precision from 48*atan(1/5)-12*atan(1/239)
    # by summing the alternating series through 440 terms, then
    # applying six reciprocal Newton steps from a binary64 seed.
    var a = _Dyadic()
    a.sign = 1
    a.base = -27
    a.words = [
        1577468684220477297,
        12607236316686188935,
        16535833134640871072,
        3146800325050888566,
        14003185203135678088,
        7369086243350166538,
        5114755355537114241,
        18264335851009039962,
        1032975098938954225,
        1296819665925978668,
        9956296586269934375,
        16779273627149335956,
        16324340542648351836,
        16683889532602537715,
        5946959610481414703,
        15756246450524188333,
        8028622094675663881,
        3765846057999873107,
        15103404852263250528,
        2792335481823158464,
        3051841694737035573,
        6224405494611417178,
        5273923013051917093,
        6128713670380702608,
        2634727021232909664,
        18400551358245162912,
        1957260335521334150,
    ]
    return a^


@inline(.never)
def _huge_airy(a: Float64, second: Bool, derivative: Bool) -> Float64:
    # a >= 2^36. The first omitted oscillatory correction is below
    # 2e-17 times the envelope. Avoid forming a*sqrt(a) in binary64.
    var p = frexp(a)
    var m = p[0]
    var e = Int(p[1])
    if e % 2:
        e -= 1
        m *= 2
    var u = _Dyadic(m)
    var r = _Dyadic(1 / sqrt(m))
    var half = _Dyadic(0.5)
    var three = _Dyadic(3)
    for _ in range(6):
        var next = r.product(half).product(
            three.plus(u.product(r.product(r)), -1)
        )
        # Retain at least 1728 fractional bits through the final
        # rescaling by at most 2^1536.
        var drop = max(0, -27 - next.base)
        if drop:
            var kept = List[UInt64](next.words[drop:])
            next.words = kept^
            next.base += drop
            next._normalize()
        r = next^
    # Cycles = 2^(3e/2) * m^2 * (1/sqrt(m)) / (3*pi).
    var shift = 3 * (e // 2)
    var phase = u.product(u).product(r).product(_inverse_three_pi())
    phase = phase.product(_Dyadic(ldexp(Float64(1), Int32(shift % 64))))
    phase.base += shift // 64
    if phase.base + len(phase.words) > 0:
        phase.words.shrink(max(0, -phase.base))
        phase._normalize()
    var shifted = phase.plus(_Dyadic(0.125)).product(_Dyadic(2))
    var n = round(shifted.scaled(0))
    var f = shifted.plus(_Dyadic(n), -1).scaled(0)
    var (s, c, _) = _half_cell[1](f)
    var factor = Float64(0.56418958354775628695)
    if n == 1:
        factor = -factor
    var q = sqrt(sqrt(a))
    if derivative:
        return factor * q * (s if second else -c)
    return (factor / q) * (c if second else s)
