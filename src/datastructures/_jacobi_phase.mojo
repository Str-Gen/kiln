"""Reduce large Jacobi phases before rounding a complete period."""

from std.math import frexp, floor, ldexp, pi, round, sqrt
from ._root_dyadic import _Dyadic
from ._float_pair import _FloatPair
from ._special import SpecialFunctionError


def _inverse_tau() -> _Dyadic:
    # First 36 fractional words of 1/(2*pi), least significant first.
    # Use pi = 16 atan(1/5) - 4 atan(1/239), evaluating each alternating
    # series in fixed point with a guard word, then divide and truncate.
    var result = _Dyadic()
    result.sign = 1
    result.base = -36
    result.words = [
        12766385887384125443,
        14227299127892799728,
        13734770903043805390,
        7060597910666152218,
        2868379329144594375,
        17352168960460036030,
        914432570203873134,
        12213693750464974074,
        13216887554156413263,
        11589575063185491753,
        464110401319731786,
        6357005628251754993,
        4720200487576332850,
        2558033730993965516,
        1830257328170474000,
        7672133033305671362,
        18173131739658784135,
        1549462648408431338,
        11168601535743743810,
        14934444879404901562,
        6722166367014452318,
        15263138777117751947,
        15802462262049030765,
        18143811452576897863,
        14410997638931506691,
        2819561105158720014,
        5648769086999809661,
        4208363204685324176,
        13411875259589513505,
        4577762542105553359,
        113236205062349959,
        7910884519577875640,
        9193070505571053912,
        3952090531849364496,
        9154082963658192752,
        2935890503282001226,
    ]
    return result^


def _trim(var a: _Dyadic) -> _Dyadic:
    var drop = -36 - a.base
    if drop > 0:
        if drop >= len(a.words):
            return _Dyadic()
        var kept = List[UInt64](a.words[drop:])
        a.words = kept^
        a.base += drop
        a._normalize()
    return a^


def _scale(var a: _Dyadic, shift: Int) -> _Dyadic:
    if shift % 64:
        a = a.product(_Dyadic(ldexp(Float64(1), Int32(shift % 64))))
    a.base += shift // 64
    return a^


def _root(x: _Dyadic) -> _Dyadic:
    # Normalized arguments lie in [2^-55,1]. Each inverse square root
    # step approximately doubles the precision of the binary64 seed.
    var r = _Dyadic(1 / sqrt(x.scaled(0)))
    var three = _Dyadic(3)
    var half = _Dyadic(0.5)
    for _ in range(6):
        var correction = three.plus(x.product(r.product(r)), -1)
        r = _trim(half.product(r).product(correction))
    return _trim(x.product(r))


@inline(.never)
def _huge(
    k: Float64, u: Float64, i: Int
) raises SpecialFunctionError -> Tuple[Float64, Float64]:
    # The required phase in turns is u*AGM(1,sqrt(1-k²))/(2*pi).
    # Above unit modulus use homogeneity to form AGM(k,sqrt(k²-1))
    # directly, leaving its power of two aside until the last step.
    var one = _Dyadic(1)
    var modulus = _Dyadic(k)
    var squared = modulus.product(modulus)
    var shift = 0
    var a = _Dyadic(1)
    var b: _Dyadic
    if k > 1:
        var parts = frexp(k)
        shift = Int(parts[1])
        a = _Dyadic(parts[0])
        b = _root(_trim(_scale(squared.plus(one, -1), -2 * shift)))
    else:
        b = _root(_trim(one.plus(squared, -1)))
    var half = _Dyadic(0.5)
    for _ in range(18):
        var difference = a.plus(b, -1)
        if (
            not difference.sign
            or difference.base + len(difference.words) <= -35
        ):
            var phase = _scale(
                a.product(_Dyadic(u)).product(_inverse_tau()), shift
            )
            if phase.base + len(phase.words) > 0:
                phase.words.shrink(max(0, -phase.base))
                phase._normalize()
            var turns = phase.product(_Dyadic(2))
            var n = round(turns.scaled(0))
            var r = turns.plus(_Dyadic(n), -1).scaled(0)
            return r * pi, Float64(-1 if n == 1 else 1)
        var mean = _trim(a.plus(b).product(half))
        b = _root(_trim(a.product(b)))
        a = mean^
    raise SpecialFunctionError.convergence_failure(i)


def _sqrt_pair(a: _FloatPair) -> _FloatPair:
    var x = sqrt(a.hi)
    return _FloatPair._normalize(x, ((-x).fma(x, a.hi) + a.lo) / (2 * x))


@inline(.never)
def _reduce_jacobi(
    k: Float64, u: Float64, i: Int
) raises SpecialFunctionError -> Tuple[Float64, Float64]:
    if u * max(Float64(1), k) >= Float64(1 << 46):
        return _huge(k, u, i)
    comptime F = _FloatPair
    var a = F(1)
    var b = F(k)
    var x = F(u)
    if k > 1:
        x = x * b
        b = a / b
    b = _sqrt_pair((a - b) * (a + b))
    for _ in range(14):
        if abs(a.hi - b.hi) < 1e-16:
            a = (a + b) * F(0.5)
            break
        var mid = (a + b) * F(0.5)
        b = _sqrt_pair(a * b)
        a = mid
    var p = F(pi, 1.22464679914735317723e-16)
    var scaled = x * a
    var n = round((scaled / p).hi)
    var r = scaled - p * F(n)
    return r.hi, Float64(1 if n == 2 * floor(n / 2) else -1)
