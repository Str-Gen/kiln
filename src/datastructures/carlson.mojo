"""Real symmetric elliptic integrals with a shared duplication kernel."""

from std.collections import ImmSpan
from std.math import asinh, ldexp, nan, atan2, isfinite, log, max, min, pi, sqrt

from ._binary_scale import _Wide
from ._probability import _load_tail
from ._special import SpecialFunctionError, _special_width, _special_blocks


enum _Form(Equatable, ImplicitlyCopyable):
    case rc
    case rf
    case rd
    case rj


def _rc_roots[
    w: SIMDLength, //
](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # RC(a²,b²). Form the root of the difference from the two roots
    # to retain accuracy for adjacent arguments on either side.
    comptime V = SIMD[.float64, w]
    var t = sqrt(abs(a - b) * (a + b))
    var same = a.eq(b)
    var den = same.select(1.0, t)
    var v = V(0)
    if a.lt(b).reduce_or():
        v = atan2(t, a) / den
    if a.gt(b).reduce_or():
        v = a.gt(b).select(asinh(t / b) / den, v)
    return same.select(1 / b, v)


def _third_term[
    w: SIMDLength, //
](a: SIMD[.float64, w], b: SIMD[.float64, w]) -> SIMD[.float64, w]:
    # RC(1,1+e) = integral from 0 to 1 of 1/(1+e*t²).
    var e = ((b - a) / a) * ((b + a) / a)
    var small = abs(e).lt(0.001)
    if not small.reduce_or():
        return _rc_roots(a, b)
    var series = 1 - e * (
        1.0 / 3 - e * (1.0 / 5 - e * (1.0 / 7 - e * (1.0 / 9 - e / 11)))
    )
    if small.reduce_and():
        return series / a
    return small.select(series / a, _rc_roots(a, b))


def _finish[
    w: SIMDLength, //, form: _Form
](
    x: SIMD[.float64, w],
    y: SIMD[.float64, w],
    z: SIMD[.float64, w],
    p: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    # Expand the product of inverse square roots about the weighted
    # mean. For RD and RJ the extra denominator contributes two roots.
    var mean = x + y + z
    comptime if form == _Form.rf:
        mean /= 3
    else:
        mean = (mean + 2 * p) / 5
    var a = (mean - x) / mean
    var b = (mean - y) / mean
    var c = (mean - z) / mean
    var a2 = a * a
    var b2 = b * b
    var c2 = c * c
    var s2 = a2 + b2 + c2
    var s3 = a2 * a + b2 * b + c2 * c
    var s4 = a2 * a2 + b2 * b2 + c2 * c2
    var s5 = a2 * a2 * a + b2 * b2 * b + c2 * c2 * c
    comptime if form != _Form.rf:
        var d = (mean - p) / mean
        var d2 = d * d
        s2 += 2 * d2
        s3 += 2 * d2 * d
        s4 += 2 * d2 * d2
        s5 += 2 * d2 * d2 * d
    var c_2 = s2 / 4
    var c_3 = s3 / 6
    var c_4 = s4 / 8 + c_2 * c_2 / 2
    var c_5 = s5 / 10 + c_2 * c_3
    comptime if form == _Form.rf:
        return (1 + (c_2 / 5 + c_3 / 7 + c_4 / 9 + c_5 / 11)) / sqrt(mean)
    else:
        return (1 + 3 * (c_2 / 7 + c_3 / 9 + c_4 / 11 + c_5 / 13)) / (
            mean * sqrt(mean)
        )


def _duplicate[
    w: SIMDLength, //, form: _Form, combine_rg: Bool = False
](
    var x: SIMD[.float64, w],
    var y: SIMD[.float64, w],
    var z: SIMD[.float64, w],
    var p: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    comptime assert not combine_rg or form == _Form.rd
    # In the normalized RG specialization x <= z <= y = 1.
    var first = x
    var middle = z
    var factor = V(1)
    var total = V(0)
    # Each step quarters the spread. One step makes every radicand
    # positive, including the possibly zero starting coordinate.
    for _ in range(704):
        var lo = min(x, min(y, z))
        var hi = max(x, max(y, z))
        comptime if form == _Form.rj:
            lo = min(lo, p)
            hi = max(hi, p)
        var active = (hi - lo).gt(lo / 2048)
        if not active.reduce_or():
            var value = total + factor * _finish[form](x, y, z, p)
            comptime if combine_rg:
                # The RF coordinates follow the same duplication. Keeping
                # the median as RD's distinguished argument makes all
                # three contributions nonnegative.
                var rf = _finish[_Form.rf](x, y, z, p)
                var gap = (middle - first) * (1 - middle)
                return (
                    middle * rf + gap * value / 3 + sqrt(first / middle)
                ) * 0.5
            else:
                return value
        var a = sqrt(x)
        var b = sqrt(y)
        var c = sqrt(z)
        var shift = a * b + c * (a + b)
        comptime if form == _Form.rd:
            var term = 3 * factor / (c * (z + shift))
            total += active.select(term, 0)
        elif form == _Form.rj:
            var t = p * (a + b + c) + a * b * c
            var u = sqrt(p) * (p + shift)
            total += active.select(3 * factor * _third_term(t, u), 0)
        comptime if form != _Form.rf:
            factor = active.select(factor * 0.25, factor)
        x = active.select((x + shift) * 0.25, x)
        y = active.select((y + shift) * 0.25, y)
        z = active.select((z + shift) * 0.25, z)
        comptime if form == _Form.rd:
            p = z
        elif form == _Form.rj:
            p = active.select((p + shift) * 0.25, p)
    return V(nan[.float64]())


def _root(x: _Wide) -> _Wide:
    var half = x.exponent // 2
    return _Wide(sqrt(x.fraction * (2.0 if x.exponent % 2 else 1.0)), half)


def _wide_rc(a: _Wide, b: _Wide) -> _Wide:
    # Given the roots, the limits for a/b near zero and infinity
    # avoid materializing a ratio outside binary64.
    if a.fraction == 0 or b.exponent - a.exponent > 56:
        return _Wide(pi / 2) / b
    if a.exponent - b.exponent > 56:
        var ratio = log(a.fraction / b.fraction) + Float64(
            a.exponent - b.exponent + 1
        ) * log(Float64(2))
        return _Wide(ratio) / a
    return _Wide(_rc_roots((a / b).value(), Float64(1))) / b


def _principal_rc(x: _Wide, y: _Wide) -> _Wide:
    var a = _root(x)
    var b = _root(y)
    if a.fraction == 0 or b.exponent - a.exponent > 56:
        return a / y
    if a.exponent - b.exponent > 56:
        return _wide_rc(a, b)
    return _Wide(asinh((a / b).value())) / _root(x + y)


def _near(x: _Wide, y: _Wide) -> Bool:
    return y.fraction != 0 and abs((x / y).value() - 1) < 1e-9


def _wide_duplicate[
    form: _Form
](
    var x: _Wide, var y: _Wide, var z: _Wide, var p: _Wide
) raises SpecialFunctionError -> _Wide:
    var factor = _Wide(1)
    var total = _Wide(0)
    comptime if form == _Form.rj:
        if p.exponent > max(x.exponent, y.exponent, z.exponent) + 124:
            # 0 <= 3RF/p - RJ <= 3*pi/(2*p^1.5).
            return _Wide(3) * _wide_duplicate[_Form.rf](x, y, z, z) / p
    for _ in range(1100):
        if _near(x, p) and _near(y, p) and _near(z, p):
            comptime if form == _Form.rf:
                return _Wide(1) / _root((x + y + z) / _Wide(3))
            else:
                var mean = (x + y + z + _Wide(2) * p) / _Wide(5)
                return total + factor / (mean * _root(mean))
        var a = _root(x)
        var b = _root(y)
        var c = _root(z)
        var shift = a * b + c * (a + b)
        comptime if form == _Form.rd:
            total = total + _Wide(3) * factor / (c * (z + shift))
        elif form == _Form.rj:
            var t = p * (a + b + c) + a * b * c
            var u = _root(p) * (p + shift)
            total = total + _Wide(3) * factor * _wide_rc(t, u)
        factor.exponent -= 2
        x = x + shift
        y = y + shift
        z = z + shift
        x.exponent -= 2
        y.exponent -= 2
        z.exponent -= 2
        comptime if form == _Form.rj:
            p = p + shift
            p.exponent -= 2
        else:
            p = z
    raise SpecialFunctionError.convergence_failure(0)


def _gap(x: _Wide, y: _Wide, q: _Wide) -> _Wide:
    # Form sqrt(x*y)-q. Very close inputs can agree in the first
    # 53 bits of their products. Recover the difference before division.
    var root = _root(x * y)
    if x.fraction == 0 or abs(root.exponent - q.exponent) > 1:
        return root + _Wide(-q.fraction, q.exponent)
    var a = x.fraction
    var b = ldexp(y.fraction, Int32(x.exponent + y.exponent - 2 * q.exponent))
    var c = q.fraction
    var rounded = c * c
    var diff = a.fma(b, -rounded) - c.fma(c, -rounded)
    return _Wide(diff, 2 * q.exponent) / (root + q)


def _signed_asinh(x: _Wide) -> _Wide:
    if x.exponent < -28 or x.fraction == 0:
        return x
    if x.exponent > 55:
        var v = log(abs(x.fraction)) + Float64(x.exponent + 1) * log(Float64(2))
        return _Wide(-v if x.fraction < 0 else v)
    return _Wide(asinh(x.value()))


def _residual(t: Float64, x: Float64, y: Float64, a: Float64) -> Float64:
    var s = sqrt(1 + t)
    return sqrt((t / (t + x)) * (t / (t + y))) * (t / ((s + 1) * (s + a) * s))


def _separated_rj(x: _Wide, y: _Wide, z: _Wide, q: _Wide, rf: _Wide) -> _Wide:
    # Here z dominates y and q. Subtract the value of 1/sqrt(z+t)
    # at the pole. The first integral has an elementary primitive.
    # Split the smooth remainder into RF and a bounded integral in
    # log(t/z) so a huge exponent gap needs no additional samples.
    var gap = _gap(x, y, q)
    var arg = gap / (_root(q) * (_root(x) + _root(y)))
    var leading = _signed_asinh(arg) / _root((x + q) * (y + q) * (z + q))
    var a = sqrt(1 + (q / z).value())
    var u = (x / z).value()
    var v = (y / z).value()
    var correction = Float64(0)
    var t = ldexp(Float64(1), -60)
    for _ in range(181):
        correction += _residual(t, u, v, a) + _residual(
            t * sqrt(Float64(2)), u, v, a
        )
        t *= 2
    correction *= log(Float64(2)) / 4
    var tail = (rf + _Wide(-correction) / _root(z)) * _Wide(a / (1 + a))
    return _Wide(3) * (leading + _Wide(-1) * tail / (z + q))


def _principal_rj(
    a: Float64, b: Float64, c: Float64, q: _Wide
) raises SpecialFunctionError -> _Wide:
    # Move the pole off the integration interval using the largest
    # radicand. The positive transformed parameter is a sum of products.
    var low = min(a, min(b, c))
    var mid = max(min(a, b), min(max(a, b), c))
    var high = max(a, max(b, c))
    var x = _Wide(low)
    var y = _Wide(mid)
    var z = _Wide(high)
    var den = z + q
    var p = (x * _Wide(high - mid) + z * (y + q)) / den
    var gap = _Wide(high - low) * _Wide(high - mid) / den
    var rf = _wide_duplicate[_Form.rf](x, y, z, z)
    if low != 0 and high / 32 > max(mid, q.value()):
        return _separated_rj(x, y, z, q, rf)
    var rj = _wide_duplicate[_Form.rj](x, y, z, p)
    var sum = x * y + p * q
    var rc = _wide_rc(_root(sum), _root(p * q))
    var positive = _Wide(3) * _root((x * y * z) / sum) * rc
    return (positive + _Wide(-1) * (gap * rj + _Wide(3) * rf)) / den


def _repair[
    form: _Form
](
    x: Float64, y: Float64, z: Float64, p: Float64, i: Int
) raises SpecialFunctionError -> Float64:
    if not (isfinite(x) and isfinite(y) and isfinite(z) and isfinite(p)):
        raise SpecialFunctionError.nonfinite_argument(i)
    if x < 0:
        raise SpecialFunctionError.domain(i)
    comptime if form == _Form.rc:
        if y == 0:
            raise SpecialFunctionError.pole(i)
        if y < 0:
            return _principal_rc(_Wide(x), _Wide(-y)).value()
        return _wide_rc(_root(_Wide(x)), _root(_Wide(y))).value()
    else:
        if y < 0 or z < 0:
            raise SpecialFunctionError.domain(i)
        if (x == 0 and y == 0) or (z == 0 and (x == 0 or y == 0)):
            raise SpecialFunctionError.pole(i)
        comptime if form != _Form.rf:
            if p == 0:
                raise SpecialFunctionError.pole(i)
        try:
            comptime if form == _Form.rj:
                if p < 0:
                    return _principal_rj(x, y, z, _Wide(-p)).value()
            return _wide_duplicate[form](
                _Wide(x), _Wide(y), _Wide(z), _Wide(p)
            ).value()
        except:
            raise SpecialFunctionError.convergence_failure(i)


@inline(.always)
def _ordinary[
    w: SIMDLength, //, limit: Int
](v: SIMD[.float64, w]) -> SIMD[.bool, w]:
    comptime upper = ldexp(Float64(1), Int32(limit))
    return v.ge(1 / upper) & v.le(upper)


def _signed_rj[
    w: SIMDLength, //
](
    x: SIMD[.float64, w],
    y: SIMD[.float64, w],
    z: SIMD[.float64, w],
    p: SIMD[.float64, w],
) -> SIMD[.float64, w]:
    var q = abs(p)
    var negative = p.lt(0)
    var a = min(x, min(y, z))
    var b = max(min(x, y), min(max(x, y), z))
    var c = max(x, max(y, z))
    comptime far = ldexp(Float64(1), 124)
    var distant = q.gt(c * far)
    if not (negative | distant).reduce_or():
        return _duplicate[_Form.rj](a, b, c, p)
    var rf = _duplicate[_Form.rf](a, b, c, c)
    var den = c + q
    var adjusted = (a * (c - b) + c * (b + q)) / den
    var use_limit = distant & ~negative
    var target = negative.select(adjusted, use_limit.select(c, p))
    var result = _duplicate[_Form.rj](a, b, c, target)
    if negative.reduce_or():
        var gap = (c - a) * (c - b) / den
        var product = adjusted * q
        var sum = a * b + product
        var rc = _rc_roots(sqrt(sum), sqrt(product))
        var correction = 3 * sqrt(a * b * c / sum) * rc
        result = negative.select(
            (correction - (gap * result + 3 * rf)) / den, result
        )
    return use_limit.select(3 * rf / q, result)


def _evaluate[
    w: SIMDLength, //, form: _Form
](
    x: SIMD[.float64, w],
    y: SIMD[.float64, w],
    z: SIMD[.float64, w],
    p: SIMD[.float64, w],
    base: Int,
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var factor = V(1)
    var scale = V(1)
    comptime if form == _Form.rj:
        # Keep the cubic products normal. Rescale large or small
        # clusters together by 4^171 and undo the homogeneity at exit.
        comptime edge = ldexp(Float64(1), 320)
        comptime up = ldexp(Float64(1), 342)
        comptime undo = ldexp(Float64(1), 513)
        var hi = max(max(x, y), max(z, abs(p)))
        var large = hi.gt(edge)
        var small = hi.lt(1 / edge)
        scale = large.select(V(1 / up), small.select(V(up), V(1)))
        factor = large.select(V(1 / undo), small.select(V(undo), V(1)))
    comptime limit = 320 if form == _Form.rj else 650
    var a = _ordinary[limit](x * scale)
    var b = _ordinary[limit](y * scale)
    var ok = (a | x.eq(0)) & b
    comptime if form == _Form.rc:
        ok = (a | x.eq(0)) & _ordinary[limit](abs(y))
    else:
        var c = _ordinary[limit](z * scale)
        ok = (ok & c) | (a & y.eq(0) & c) | (a & b & z.eq(0))
        comptime if form == _Form.rj:
            ok &= _ordinary[limit](abs(p) * scale)
            var lo = min(x, min(y, z))
            var mid = max(min(x, y), min(max(x, y), z))
            var high = max(x, max(y, z))
            ok &= ~(p.lt(0) & lo.gt(0) & (high / 32).gt(max(mid, abs(p))))
        elif form == _Form.rd:
            ok &= c
    var result = V(0)
    if ok.reduce_or():
        var xx = ok.select(x * scale, 1)
        var yy = ok.select(y * scale, 1)
        comptime match form:
            case .rc:
                var a_root = sqrt(xx)
                var b_root = sqrt(abs(yy))
                if yy.gt(0).reduce_or():
                    result = _rc_roots(a_root, b_root)
                if yy.lt(0).reduce_or():
                    result = yy.lt(0).select(
                        asinh(a_root / b_root) / sqrt(xx + abs(yy)), result
                    )
            case .rj:
                result = factor * _signed_rj(
                    xx, yy, ok.select(z * scale, 1), ok.select(p * scale, 1)
                )
            case .rf | .rd:
                result = _duplicate[form](
                    xx, yy, ok.select(z, 1), ok.select(z, 1)
                )
    if not (ok & isfinite(result)).reduce_and():
        for j in range(w):
            if not ok[j]:
                result[j] = _repair[form](x[j], y[j], z[j], p[j], base + j)
            elif not isfinite(result[j]):
                raise SpecialFunctionError.convergence_failure(base + j)
            if not isfinite(result[j]):
                raise SpecialFunctionError.overflow(base + j)
    return result


def _many[
    form: _Form, w: Int
](
    x: ImmSpan[Float64, _],
    y: ImmSpan[Float64, _],
    z: ImmSpan[Float64, _],
    p: ImmSpan[Float64, _],
) raises SpecialFunctionError -> List[Float64]:
    _special_width[w]()
    if len(x) != len(y) or len(x) != len(z) or len(x) != len(p):
        raise SpecialFunctionError.length_mismatch()

    def kernel(
        a: SIMD[.float64, w], i: Int
    ) raises SpecialFunctionError {y, z, p} -> SIMD[.float64, w]:
        return _evaluate[form](
            a, _load_tail[w](y, i), _load_tail[w](z, i), _load_tail[w](p, i), i
        )

    return _special_blocks[w](x, kernel)


def ellint_rc(x: Float64, y: Float64) raises SpecialFunctionError -> Float64:
    """Evaluate RC(x, y) for finite x >= 0 and nonzero y.

    Use the real Cauchy principal value for y < 0.
    Bounded binary64 work and constant storage.
    """
    return _evaluate[_Form.rc](x, y, y, y, 0)


def ellint_rc_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply ellint_rc to equally long borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values. Report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Form.rc, width](x, y, y, y)


def ellint_rf(
    x: Float64, y: Float64, z: Float64
) raises SpecialFunctionError -> Float64:
    """Evaluate RF(x, y, z) on nonnegative finite arguments.

    At most one of x, y and z may be zero.
    Bounded binary64 work and constant storage.
    """
    return _evaluate[_Form.rf](x, y, z, z, 0)


def ellint_rf_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _], z: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply ellint_rf to equally long borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values. Report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Form.rf, width](x, y, z, z)


def ellint_rd(
    x: Float64, y: Float64, z: Float64
) raises SpecialFunctionError -> Float64:
    """Evaluate RD(x, y, z) on finite x, y >= 0 and z > 0.

    Require x or y positive. Reject a result that overflows.
    Bounded binary64 work and constant storage.
    """
    return _evaluate[_Form.rd](x, y, z, z, 0)


def ellint_rd_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _], z: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply ellint_rd to equally long borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values. Report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Form.rd, width](x, y, z, z)


def ellint_rj(
    x: Float64, y: Float64, z: Float64, p: Float64
) raises SpecialFunctionError -> Float64:
    """Evaluate RJ(x, y, z, p) on the RF domain and finite, nonzero p.

    Use the real Cauchy principal value for p < 0. Reject overflow.
    Bounded binary64 work and constant storage.
    """
    return _evaluate[_Form.rj](x, y, z, p, 0)


def ellint_rj_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _],
    y: ImmSpan[Float64, _],
    z: ImmSpan[Float64, _],
    p: ImmSpan[Float64, _],
) raises SpecialFunctionError -> List[Float64]:
    """Apply ellint_rj to equally long borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values. Report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    return _many[_Form.rj, width](x, y, z, p)


def _rg[
    w: SIMDLength, //
](
    x: SIMD[.float64, w], y: SIMD[.float64, w], z: SIMD[.float64, w], base: Int
) raises SpecialFunctionError -> SIMD[.float64, w]:
    comptime V = SIMD[.float64, w]
    var finite = isfinite(x) & isfinite(y) & isfinite(z)
    var lo = min(x, min(y, z))
    var ok = finite & lo.ge(0)
    if not ok.reduce_and():
        for j in range(w):
            if not finite[j]:
                raise SpecialFunctionError.nonfinite_argument(base + j)
            if lo[j] < 0:
                raise SpecialFunctionError.domain(base + j)
    var mid = max(min(x, y), min(max(x, y), z))
    var hi = abs(max(x, max(y, z)))
    var scale = hi.eq(0).select(V(1), hi)
    var a = lo / scale
    var b = mid / scale
    # Dropping coordinates below 2^-120 changes the spherical
    # norm average by at most 2^-60 on the normalized scale.
    comptime cutoff = ldexp(Float64(1), Int32(-120))
    var line = b.lt(cutoff)
    var first = line.select(V(1), a.lt(cutoff).select(V(0), a))
    var middle = line.select(V(1), b)
    var r = _duplicate[_Form.rd, True](first, V(1), middle, middle)
    return sqrt(hi) * line.select(V(0.5), r)


def ellint_rg(
    x: Float64, y: Float64, z: Float64
) raises SpecialFunctionError -> Float64:
    """Return Carlson RG of finite nonnegative arguments, including zeros.

    All zero returns positive zero. Bounded work and constant storage
    for binary64. See docs/elliptic-complements.md.
    """
    return _rg(x, y, z, 0)


def ellint_rg_many[
    width: Int = 1
](
    x: ImmSpan[Float64, _], y: ImmSpan[Float64, _], z: ImmSpan[Float64, _]
) raises SpecialFunctionError -> List[Float64]:
    """Apply RG to equal borrowed spans. Width 1, 2, 4 or 8.

    Check lengths before values and report the first failing position.
    Use O(1+n) time, O(width) scratch and n owned results, empty for n=0.
    """
    _special_width[width]()
    if len(x) != len(y) or len(y) != len(z):
        raise SpecialFunctionError.length_mismatch()

    def kernel(
        a: SIMD[.float64, width], i: Int
    ) raises SpecialFunctionError {y, z} -> SIMD[.float64, width]:
        return _rg(a, _load_tail[width](y, i), _load_tail[width](z, i), i)

    return _special_blocks[width](x, kernel)
