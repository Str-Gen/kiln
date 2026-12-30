"""Legendre elliptic integrals on real arcs, using the modulus convention."""

from std.collections import ImmSpan
from std.math import atan2, copysign, cos, floor, isfinite, pi, round, sin, sqrt
from ._float_pair import _FloatPair
from ._probability import _load_tail
from ._special import SpecialFunctionError, _special_blocks, _special_width
from .arithmetic_geometric import _agm_step
from .carlson import _duplicate, _Form


enum _Kind(Equatable, ImplicitlyCopyable):
    case first
    case second
    case third
    case d


comptime _HALF_PI = Float64(pi / 2)
comptime _LARGE_ANGLE = Float64(1 << 46)


def _quadrant[
    w: SIMDLength, //
](a: SIMD[.float64, w]) -> Tuple[
    SIMD[.float64, w], SIMD[.float64, w], SIMD[.float64, w], SIMD[.bool, w]
]:
    # Express an unsigned arc as an even count of quarter periods
    # plus or minus one arc in the first quadrant. For odd quadrants
    # find the small cosine from the residual before taking the sine.
    comptime V = SIMD[.float64, w]
    var q = round(a / _HALF_PI)
    var odd = q.ne(2 * floor(q / 2))
    var t = (-q).fma(V(_HALF_PI), a)
    t = (-q).fma(V(6.12323399573676588613e-17), t)
    t = a.eq(_HALF_PI).select(V(0), t)
    var left = t.le(0)
    var periods = q + odd.select(left.select(V(-1), V(1)), V(0))
    var small = abs(sin(t))
    var large = cos(t)
    return (
        periods,
        odd.select(large, small),
        odd.select(small, large),
        odd ^ left,
    )


def _d_arc[
    w: SIMDLength, //
](s: SIMD[.float64, w], x: SIMD[.float64, w], y: SIMD[.float64, w]) -> SIMD[
    .float64, w
]:
    # D = sin(phi)^3 RD(x,y,1)/3. Leave the cubic scale for
    # the last multiplication so small results round only once
    # on the subnormal grid. Never divide by the modulus.
    comptime V = SIMD[.float64, w]
    var rd = _duplicate[_Form.rd](x, y, V(1), V(1))
    var d = (s * s) * (s * (rd / 3))
    return (x.eq(0) & y.eq(1)).select(V(pi / 4), d)


def _arc[
    w: SIMDLength, //, form: _Kind
](
    k: SIMD[.float64, w],
    v: SIMD[.float64, w],
    s: SIMD[.float64, w],
    c: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # k < 1 and -8 <= v < 1. Keep small complements explicit.
    comptime V = SIMD[.float64, w]
    var t = s * s
    var x = c * c
    var y = x + (1 - k) * (1 + k) * t
    comptime if form == _Kind.d:
        return _d_arc(s, x, y)
    var result = _duplicate[_Form.rf](x, y, V(1), V(1))
    comptime if form == _Kind.second:
        result -= ((k * k) * t / 3) * _duplicate[_Form.rd](x, y, V(1), V(1))
    elif form == _Kind.third:
        var p = x + (1 - v) * t
        result += (v * t / 3) * _duplicate[_Form.rj](x, y, V(1), p)
    return s * result


def _complete[
    w: SIMDLength, //, form: _Kind
](k: SIMD[.float64, w], v: SIMD[.float64, w]) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    comptime if form == _Kind.third or form == _Kind.d:
        return _arc[form](k, v, V(1), V(0))
    else:
        # The arithmetic-geometric mean gives K. For E subtract
        # successive squared half-differences, weighted by 1,2,4,...
        var a = V(1)
        var complement = (1 - k) * (1 + k)
        var b = sqrt(complement)
        var ratio = (1 + complement) / 2
        var weight = Float64(1)
        for _ in range(10):
            var active = (a - b).gt(a * 1e-9)
            if not active.reduce_or():
                break
            comptime if form == _Kind.second:
                var c = active.select((a - b) * 0.5, 0)
                ratio = (-c).fma(c * weight, ratio)
                weight *= 2
            var mid, root = _agm_step(a, b)
            b = active.select(root, b)
            a = active.select(mid, a)
        var first = V(pi) / (a + b)
        comptime if form == _Kind.second:
            return first * ratio
        else:
            return first


def _accurate_sine(a: Float64) -> _FloatPair:
    # Called only close to a real turning point or a pole on [0,pi/2].
    # Evaluate the series in two terms of precision before subtracting.
    comptime F = _FloatPair
    var term = F(a)
    var total = term
    var x = F(a) * F(-a)
    for i in range(1, 19):
        term = term * x / F(Float64(2 * i * (2 * i + 1)))
        total = total + term
    return total


def _negative(
    k: Float64,
    q: Float64,
    s: Float64,
    c: Float64,
    y: Float64,
    f: Float64,
    remaining: Float64,
) -> Float64:
    # For -q < -8 the direct RF minus RJ expression loses precision.
    # Transform the characteristic to (k²+q)/(1+q), carrying its
    # complement independently even if that fraction rounds to one.
    if q > Float64(1 << 116):
        var root = sqrt(q)
        return atan2(root * s, c) / root
    var m = k * k
    var v = (m + q) / (1 + q)
    var t = q / ((m + q) * (1 + q))
    var result = m / (m + q) * f + sqrt(t) * atan2(sqrt(q * v) * s * c, sqrt(y))
    if remaining != 0:
        var complement = remaining / (1 + q)
        var x = c * c
        var p = x + complement * s * s
        var j = _duplicate[_Form.rj](x, y, Float64(1), p)
        result += q / (m + q) * complement * (f + (v * s * s * s / 3) * j)
    return result


def _special_arc[
    form: _Kind
](k: Float64, v: Float64, s: Float64, c: Float64, p: Float64) -> Float64:
    var x = c * c
    var y = x + (1 - k) * (1 + k) * s * s
    comptime if form == _Kind.d:
        return _d_arc(s, x, y)
    elif form == _Kind.second:
        if k == 1:
            return s
    var f = s * _duplicate[_Form.rf](x, y, Float64(1), Float64(1))
    comptime if form == _Kind.first:
        return f
    elif form == _Kind.second:
        return f - s * (k * s) * (k * s) / 3 * _duplicate[_Form.rd](
            x, y, Float64(1), Float64(1)
        )
    else:
        if v < -8:
            return _negative(k, -v, s, c, y, f, (1 - k) * (1 + k))
        var j = _duplicate[_Form.rj](x, y, Float64(1), p)
        return f + (v * s) * s * s / 3 * j


def _crossing[
    form: _Kind
](
    k: Float64, v: Float64, a: Float64, i: Int
) raises SpecialFunctionError -> Float64:
    # The interval has no complete quarter. k>1 is permitted only
    # if |k sin(a)| <= 1. Check both radicands in the original angle.
    comptime F = _FloatPair
    var s = sin(a)
    var c = cos(a)
    var y = Float64(1)
    if k > 1:
        if k * s > 2:
            raise SpecialFunctionError.domain(i)
        var h = F(k) * _accurate_sine(a)
        y = ((F(1) - h) * (F(1) + h)).hi
        if y < 0:
            raise SpecialFunctionError.domain(i)
    var p = Float64(1)
    comptime if form == _Kind.third:
        if v > 1:
            if (v * s) * s > 2:
                raise SpecialFunctionError.pole(i)
            var high = _accurate_sine(a)
            p = (F(1) - (F(v) * high) * high).hi
            if p <= 0:
                raise SpecialFunctionError.pole(i)
        else:
            p = c * c + (1 - v) * s * s
    if k <= 1:
        return _special_arc[form](k, v, s, c, p)
    # Symmetry of RF and RJ interchanges the first two radicands.
    # RD also has this symmetry, but retains the original k² factor.
    var x = c * c
    comptime if form == _Kind.d:
        return _d_arc(s, x, y)
    var result = _duplicate[_Form.rf](x, y, Float64(1), Float64(1))
    comptime if form == _Kind.second:
        result -= (
            (k * s)
            * (k * s)
            / 3
            * _duplicate[_Form.rd](x, y, Float64(1), Float64(1))
        )
    elif form == _Kind.third:
        if v / k / k < -8:
            # Reduce to reciprocal modulus without subtracting its
            # rounded square from one. The transformed y equals x.
            var remaining = (k - 1) / k * ((k + 1) / k)
            return (
                _negative(
                    1 / k,
                    -v / k / k,
                    k * s,
                    sqrt(y),
                    x,
                    k * s * result,
                    remaining,
                )
                / k
            )
        result += (v * s) * s / 3 * _duplicate[_Form.rj](x, y, Float64(1), p)
    return s * result


def _repair[
    form: _Kind, complete: Bool
](
    k: Float64, v: Float64, phi: Float64, i: Int
) raises SpecialFunctionError -> Float64:
    if not (isfinite(k) and isfinite(v) and isfinite(phi)):
        raise SpecialFunctionError.nonfinite_argument(i)
    comptime if form != _Kind.d:
        if k == 0 and v == 0:
            return _HALF_PI if complete else phi
    var a = abs(phi)
    comptime if not complete:
        if a < _HALF_PI:
            return copysign(_crossing[form](k, v, a, i), phi)
    if k > 1:
        raise SpecialFunctionError.domain(i)
    comptime if form != _Kind.second:
        if k == 1:
            raise SpecialFunctionError.pole(i)
    comptime if form == _Kind.third:
        if v >= 1:
            raise SpecialFunctionError.pole(i)
    var whole = _special_arc[form](k, v, 1, 0, 1 - v)
    comptime if complete:
        return whole
    else:
        if a >= _LARGE_ANGLE:
            return (whole / _HALF_PI) * phi
        var (count, s, c, subtract) = _quadrant(a)
        var part = _special_arc[form](k, v, s, c, c * c + (1 - v) * s * s)
        return copysign(count * whole + (-part if subtract else part), phi)


def _group[
    w: SIMDLength, //, form: _Kind, complete: Bool
](
    modulus: SIMD[.float64, w],
    characteristic: SIMD[.float64, w],
    angle: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var regular = abs(modulus).lt(1)
    comptime if form == _Kind.third:
        regular &= characteristic.ge(-8) & characteristic.lt(1)
    comptime if not complete:
        regular &= abs(angle).lt(_LARGE_ANGLE)
    var value = V(0)
    if regular.reduce_or():
        var k = regular.select(abs(modulus), 0)
        var v = regular.select(characteristic, 0)
        comptime if complete:
            value = _complete[form](k, v)
        else:
            var a = regular.select(abs(angle), 0)
            var (periods, s, c, subtract) = _quadrant(a)
            value = _arc[form](k, v, s, c)
            if periods.ne(0).reduce_or():
                var whole = _complete[form](k, v)
                value = periods * whole + subtract.select(-value, value)
            value = copysign(value, angle)
            comptime if form != _Kind.d:
                value = (k.eq(0) & v.eq(0)).select(angle, value)
    if not regular.reduce_and():
        for j in range(w):
            if not regular[j]:
                value[j] = _repair[form, complete](
                    abs(modulus[j]), characteristic[j], angle[j], base + j
                )
            if not isfinite(value[j]):
                raise SpecialFunctionError.overflow(base + j)
    return value


def _many[
    form: _Kind, complete: Bool, w: Int
](
    k: ImmSpan[Float64, _], v: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    _special_width[w]()
    if len(k) != len(v) or len(k) != len(phi):
        raise SpecialFunctionError.length_mismatch()

    def kernel(
        x: SIMD[.float64, w], i: Int
    ) raises SpecialFunctionError {v, phi} -> SIMD[.float64, w]:
        var y = SIMD[.float64, w](0)
        var z = SIMD[.float64, w](0)
        comptime if form == _Kind.third:
            y = _load_tail[w](v, i)
        comptime if not complete:
            z = _load_tail[w](phi, i)
        return _group[form, complete](x, y, z, i)

    return _special_blocks[w](k, kernel)


def ellint_1(k: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the complete first-kind integral with modulus k.

    Require finite |k| <= 1. Reject a pole at |k| = 1.
    Bounded binary64 work and constant storage.
    """
    return _group[_Kind.first, True](k, Float64(0), Float64(0), 0)


def ellint_1_many[
    width: Int = 1
](k: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply the complete first-kind integral at width 1, 2, 4 or 8.

    Borrow equal spans. Reject shape before the first invalid point.
    O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.first, True, width](k, k, k)


def ellint_1(k: Float64, phi: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the incomplete first-kind integral with modulus k.

    Use finite radians phi. Require a real arc throughout.
    Bounded binary64 work and constant storage.
    """
    return _group[_Kind.first, False](k, Float64(0), phi, 0)


def ellint_1_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply the incomplete first-kind integral at width 1, 2, 4 or 8.

    Borrow equal spans. Reject shape before the first invalid point.
    O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.first, False, width](k, k, phi)


def ellint_2(k: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the complete second-kind integral with modulus k.

    Require finite |k| <= 1.
    Bounded binary64 work and constant storage.
    """
    return _group[_Kind.second, True](k, Float64(0), Float64(0), 0)


def ellint_2_many[
    width: Int = 1
](k: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply the complete second-kind integral at width 1, 2, 4 or 8.

    Borrow equal spans. Reject shape before the first invalid point.
    O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.second, True, width](k, k, k)


def ellint_2(k: Float64, phi: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the incomplete second-kind integral with modulus k.

    Use finite radians phi. Require a real arc throughout.
    Bounded binary64 work and constant storage.
    """
    return _group[_Kind.second, False](k, Float64(0), phi, 0)


def ellint_2_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply the incomplete second-kind integral at width 1, 2, 4 or 8.

    Borrow equal spans. Reject shape before the first invalid point.
    O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.second, False, width](k, k, phi)


def ellint_3(k: Float64, v: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate the complete third-kind integral with modulus k.

    Require finite |k| <= 1. Reject a pole at |k| = 1. Require v < 1.
    Bounded binary64 work and constant storage.
    """
    return _group[_Kind.third, True](k, v, Float64(0), 0)


def ellint_3_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], v: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply the complete third-kind integral at width 1, 2, 4 or 8.

    Borrow equal spans. Reject shape before the first invalid point.
    O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.third, True, width](k, v, k)


def ellint_3(
    k: Float64, v: Float64, phi: Float64
) raises SpecialFunctionError -> Float64:
    """Evaluate the incomplete third-kind integral with modulus k.

    Use finite radians phi. Require a real arc throughout. Reject an arc reaching a pole of v.
    Bounded binary64 work and constant storage.
    """
    return _group[_Kind.third, False](k, v, phi, 0)


def ellint_3_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], v: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply the incomplete third-kind integral at width 1, 2, 4 or 8.

    Borrow equal spans. Reject shape before the first invalid point.
    O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.third, False, width](k, v, phi)


def ellint_d(k: Float64) raises SpecialFunctionError -> Float64:
    """Return complete Legendre D, integrating sin²(t)/sqrt(1-k² sin²(t)).

    Require finite |k| < 1. Report a pole at unit magnitude.
    At zero return pi/4. Bounded binary64 work and constant storage.
    """
    return _group[_Kind.d, True](k, Float64(0), Float64(0), 0)


def ellint_d_many[
    width: Int = 1
](k: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply complete D in input order at width 1, 2, 4 or 8.

    Borrow the moduli and report the first failing index. Use O(1+n)
    time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.d, True, width](k, k, k)


def ellint_d(k: Float64, phi: Float64) raises SpecialFunctionError -> Float64:
    """Integrate Legendre D from zero to a finite angle in radians.

    Require a finite modulus and a real arc. At |k|=1 the first
    quarter is a pole. Reject overflow. Bounded binary64 work and
    constant storage. See docs/elliptic-complements.md.
    """
    return _group[_Kind.d, False](k, Float64(0), phi, 0)


def ellint_d_many[
    width: Int = 1
](
    k: ImmSpan[Float64, _], phi: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply incomplete D to equal borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values and report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Kind.d, False, width](k, k, phi)
