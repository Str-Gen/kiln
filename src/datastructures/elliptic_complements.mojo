"""Real elliptic functions of a modulus and a radian amplitude."""

from std.collections import ImmSpan
from std.math import copysign, cos, isfinite, ldexp, min, pi, sin, sqrt
from ._probability import _load_tail
from ._special import SpecialFunctionError, _special_blocks, _special_width
from .carlson import _duplicate, _Form
from .elliptic_integrals import (
    _complete,
    _Kind,
    _HALF_PI,
    _LARGE_ANGLE,
    _quadrant,
)


trait _Complement:
    # Each lane receives |k| in [0,1] and a finite signed amplitude.
    @staticmethod
    def evaluate[
        w: Int
    ](k: SIMD[.float64, w], phi: SIMD[.float64, w]) -> SIMD[.float64, w]:
        ...


def _point[
    w: SIMDLength, //, Function: _Complement
](
    k: SIMD[.float64, w], phi: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    var finite = isfinite(k) & isfinite(phi)
    var valid = finite & abs(k).le(1)
    if not valid.reduce_and():
        for j in range(w):
            if not finite[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
            if abs(k[j]) > 1:
                raise SpecialFunctionError.domain(base + j)
    return Function.evaluate[w](abs(k), phi)


def _many[
    Function: _Complement, w: Int
](
    k: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    _special_width[w]()
    if len(k) != len(phi):
        raise SpecialFunctionError.length_mismatch()

    def kernel(
        a: SIMD[.float64, w], i: Int
    ) raises SpecialFunctionError {phi} -> SIMD[.float64, w]:
        return _point[Function](a, _load_tail[w](phi, i), i)

    return _special_blocks[w](k, kernel)


struct _Zeta(_Complement):
    @staticmethod
    def evaluate[
        w: Int
    ](k: SIMD[.float64, w], phi: SIMD[.float64, w]) -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        # Retain phase even for angles too large for a period count.
        var s = sin(phi)
        var c = cos(phi)
        var unit = k.eq(1)
        var a = unit.select(V(0), k)
        # For a² <= 2^-56 the coefficient differs from 1/2 by
        # less than half an ulp on either side. Use the exact limit.
        var small = a.le(ldexp(Float64(1), -28))
        var weight = V(0.5)
        if not small.reduce_and():
            var q = (1 - a) * (1 + a)
            var p = c * c + q * (s * s)
            var rj = _duplicate[_Form.rj](V(0), q, V(1), p)
            var first = _complete[_Kind.first](a, V(0))
            weight = small.select(weight, sqrt(p) * rj / (3 * first))
        var z = (a * s) * (a * c * weight)
        z = unit.select(c.lt(0).select(-s, s), z)
        var zero = k.eq(0) | abs(phi).eq(_HALF_PI) | abs(phi).eq(pi)
        return zero.select(copysign(V(0), phi), z)


def jacobi_zeta(
    k: Float64, phi: Float64
) raises SpecialFunctionError -> Float64:
    """Evaluate Jacobi zeta at finite modulus |k| <= 1 and amplitude phi.

    Use radians. At |k|=1 use sin(phi) times the sign of cos(phi).
    Return signed zero at ±pi/2 and ±pi, or k=0. Bounded work and
    constant space. See docs/elliptic-complements.md.
    """
    return _point[_Zeta](k, phi, 0)


def jacobi_zeta_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply Jacobi zeta to equal borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values and report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Zeta, width](k, phi)


struct _Lambda(_Complement):
    @staticmethod
    def evaluate[
        w: Int
    ](k: SIMD[.float64, w], phi: SIMD[.float64, w]) -> SIMD[.float64, w]:
        comptime V = SIMD[.float64, w]
        var regular = k.lt(1) & abs(phi).lt(_LARGE_ANGLE)
        var linear = phi / _HALF_PI
        if not regular.reduce_or():
            return linear
        var angle = regular.select(abs(phi), 0)
        var periods, s, c, subtract = _quadrant(angle)
        var a = regular.select(k, 0)
        var endpoint = c.eq(0)
        # Keep the third-kind parameter positive at the exact
        # quarter. Its limit is applied after the ordinary lanes.
        var part = s
        var use = a.ne(0) & (~endpoint)
        if use.reduce_or():
            var q = (1 - a) * (1 + a)
            var cc = endpoint.select(V(1), c * c)
            var t = a * a
            var delta = t + q * cc
            var p = q * cc / delta
            var rj = _duplicate[_Form.rj](V(0), q, V(1), p)
            var first = _complete[_Kind.first](a, V(0))
            # Multiply by s last, preserving tiny amplitudes.
            var slope = (q * c / sqrt(delta)) * (
                (first + (t / delta) * rj / 3) / _HALF_PI
            )
            part = use.select(min(V(1), s * slope), part)
        var total = periods + subtract.select(-part, part)
        total = angle.eq(pi).select(V(2), total)
        return regular.select(copysign(total, phi), linear)


def heuman_lambda(
    k: Float64, phi: Float64
) raises SpecialFunctionError -> Float64:
    """Evaluate Heuman's lambda at finite |k| <= 1 and finite radians phi.

    The value advances by two per pi and equals one at the first
    complete quarter. At |k|=1 use phi/(pi/2). Bounded work and
    constant space. See docs/elliptic-complements.md.
    """
    return _point[_Lambda](k, phi, 0)


def heuman_lambda_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply Heuman's lambda to equal borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values and report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Lambda, width](k, phi)
