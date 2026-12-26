"""The three principal real Jacobi elliptic functions in one descent."""

from std.collections import Array, ImmSpan
from std.math import asin, atan2, cos, copysign, exp, isfinite, sin, sqrt, tanh
from ._jacobi_phase import _reduce_jacobi
from ._probability import _load_tail
from ._special import SpecialFunctionError, _special_width


@fieldwise_init
struct JacobiElliptic(ImplicitlyCopyable):
    """Owned sn, cn and dn at the same modulus and argument. O(1) copy."""

    var sn: Float64
    var cn: Float64
    var dn: Float64


def _jacobi_group[
    w: SIMDLength, //
](
    k: SIMD[.float64, w], u: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w]
]:
    comptime V = SIMD[.float64, w]
    var valid = isfinite(k) & isfinite(u) & k.ge(0)
    if not valid.reduce_and():
        for j in range(w):
            if not (isfinite(k[j]) and isfinite(u[j])):
                raise SpecialFunctionError.nonfinite_argument(base + j)
            if k[j] < 0:
                raise SpecialFunctionError.domain(base + j)
    var circular = k.eq(0)
    var hyperbolic = k.eq(1)
    var reciprocal = k.gt(1)
    var scale = reciprocal.select(k, 1)
    var regular = ~(circular | hyperbolic)
    var x = regular.select(abs(u), 0) * scale
    # Preserve the small complement on both sides of k=1.
    var complement = abs(k - 1) / scale * ((k + 1) / scale)
    var a = V(1)
    var b = hyperbolic.select(V(1), sqrt(complement))
    var ratios = Array[V, 12](fill=0)
    var complements = Array[V, 12](fill=0)
    var depth = 0
    while True:
        var active = abs(a - b).gt(a * 4e-16)
        if not active.reduce_or():
            break
        if depth == 12:
            for j in range(w):
                if abs(a[j] - b[j]) > a[j] * 4e-16:
                    raise SpecialFunctionError.convergence_failure(base + j)
        ratios[depth] = active.select((a - b) / (a + b), 0)
        var mid = (a + b) * 0.5
        b = active.select(sqrt(a * b), b)
        complements[depth] = b / mid
        a = active.select(mid, a)
        depth += 1
    var phase = a * x
    var orientation = V(1)
    if x.gt(8).reduce_or():
        for j in range(w):
            if x[j] > 8:
                var (theta, direction) = _reduce_jacobi(
                    k[j], abs(u[j]), base + j
                )
                phase[j] = theta
                orientation[j] = direction
    phase *= Float64(1 << depth)
    while depth:
        depth -= 1
        var sine = sin(phase)
        var arg = ratios[depth] * sine
        var near = abs(arg).gt(0.99)
        var correction = asin(arg)
        if near.reduce_or():
            # Near a turning point use 1-r² = 4ab/(a+b)².
            # Form the small cosine without subtracting nearly equal values.
            var x = cos(phase)
            var y = complements[depth] * sine
            correction = near.select(
                atan2(arg, sqrt(x * x + y * y)), correction
            )
        phase = (phase + correction) * 0.5
    var s = sin(phase) * orientation * copysign(V(1), u)
    var c = cos(phase) * orientation
    var d = sqrt(c * c + complement * s * s)
    if circular.reduce_or():
        s = circular.select(sin(u), s)
        c = circular.select(cos(u), c)
        d = circular.select(V(1), d)
    if hyperbolic.reduce_or():
        var e = exp(-abs(u))
        var sech = (2 * e) / (1 + e * e)
        s = hyperbolic.select(tanh(u), s)
        c = hyperbolic.select(sech, c)
        d = hyperbolic.select(sech, d)
    return s / scale, reciprocal.select(d, c), reciprocal.select(c, d)


def jacobi_elliptic(
    k: Float64, u: Float64
) raises SpecialFunctionError -> JacobiElliptic:
    """Return sn, cn and dn for finite modulus k >= 0 and finite u.

    k=0 gives sine, cosine and one. k=1 gives tanh and two copies
    of sech. Use the reciprocal modulus above one. Bounded work and
    storage for binary64, including large-phase reduction.
    """
    var (s, c, d) = _jacobi_group(k, u, 0)
    return JacobiElliptic(s, c, d)


def jacobi_elliptic_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], u: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[JacobiElliptic]:
    """Evaluate equal borrowed spans at width 1, 2, 4 or 8.

    Check shape before the first invalid point. Use O(1+n) time,
    bounded scratch and n owned results. Empty spans give an empty list.
    """
    _special_width[width]()
    if len(k) != len(u):
        raise SpecialFunctionError.length_mismatch()
    var output = List[JacobiElliptic](capacity=len(k))
    for i in range(0, len(k), width):
        var (s, c, d) = _jacobi_group(
            _load_tail[width](k, i), _load_tail[width](u, i), i
        )
        for j in range(min(width, len(k) - i)):
            output.append(JacobiElliptic(s[j], c[j], d[j]))
    return output^
