"""Enclosures using integer reduction. See docs/interval-elementary.md."""

from std.bit import count_leading_zeros
from std.builtin.globals import global_constant
from std.collections import Array
from std.math import abs, inf, nextafter
from std.memory import bitcast
from ._exact_products import _Factor
from .real_interval import RealInterval

# Fixed-point units of 2^-112. Keep room for input exponents.
comptime _ONE = Int128(1) << 112
comptime _LOG2 = Int128(0xB17217F7D1CF79ABC9E3B39803F2)
comptime _SMALL = Float64(1) / Float64(1 << 55)


def _product(a: Int128, b: Int128) -> Int128:
    # floor(ab/2^112) for nonnegative arguments below 2 units
    # of real magnitude. Fold the low carry into the cross term.
    comptime mask = Int128((1 << 56) - 1)
    var ah = a >> 56
    var al = a & mask
    var bh = b >> 56
    var bl = b & mask
    return ah * bh + ((ah * bl + al * bh + ((al * bl) >> 56)) >> 56)


def _directed[up: Bool](value: Int128, k: Int) -> Float64:
    # Round value * 2^(k-112) directly to the binary64 grid.
    # Magnitudes used here exclude Int128.min.
    if value == 0:
        return 0
    var negative = value < 0
    var ceil = up != negative
    var a = UInt128(-value if negative else value)
    var high = 127 - Int(count_leading_zeros(a))
    var exponent = high + k - 112
    var bits: UInt64
    if exponent > 1023:
        bits = UInt64(0x7FEFFFFFFFFFFFFF) + UInt64(ceil)
    elif exponent < -1074:
        bits = UInt64(ceil)
    else:
        # Keep 53 leading bits, fewer when the exponent is subnormal.
        var shift = max(high - 52, -962 - k)
        if shift > 0:
            var kept = a >> UInt128(shift)
            bits = UInt64(kept)
            if ceil and (kept << UInt128(shift)) != a:
                bits += 1
        else:
            bits = UInt64(a) << UInt64(-shift)
        # Add the biased exponent minus the implicit bit. A carry
        # can advance to the next binade or to positive infinity.
        bits += UInt64(max(0, exponent + 1022)) << 52
    var r = bitcast[.float64](bits)
    return -r if negative else r


def _bounds(y: Int128, error: Int128, k: Int = 0) -> RealInterval:
    return RealInterval(
        _directed[False](y - error, k), _directed[True](y + error, k)
    )


def _interleaved[
    n: Int
](z: Int128, a: Array[Int128, n], b: Array[Int128, n]) -> Tuple[Int128, Int128]:
    # Horner evaluation with two independent chains of nonnegative terms.
    var even = a[n - 1]
    var odd = b[n - 1]
    for j in range(n - 2, -1, -1):
        even = a[j] + _product(z, even)
        odd = b[j] + _product(z, odd)
    return even, odd


def _exp_parts(a: Int128) -> Tuple[Int128, Int128]:
    # Even and odd powers on 0 <= a/Q <= 1/2.
    comptime ce = _coefficients[True]()
    comptime co = _coefficients[False]()
    ref evens = global_constant[ce]()
    ref odds = global_constant[co]()
    var even, odd = _interleaved(_product(a, a), evens, odds)
    return even, _product(a, odd)


def _exp_point(x: Float64) -> RealInterval:
    var top = inf[.float64]()
    if x >= 1024:
        return RealInterval(Float64.max_finite, top)
    if x <= -1075:
        return RealInterval(0, bitcast[.float64](UInt64(1)))
    if x == 0:
        return RealInterval(1)
    if abs(x) < _SMALL:
        var one = Float64(1)
        if x < 0:
            return RealInterval(nextafter(one, Float64(0)), one)
        return RealInterval(one, nextafter(one, top))

    var f = _Factor(x)
    var a = Int128(f.mantissa) << Int128(f.shift - 962)
    if a < (Int128(1) << 63):
        # Around one, resolve second-order crossings with the exact
        # square and the two bounds 1+x+x²/2 and (2+x)/(2-x).
        var u = a if f.sign > 0 else -a
        var p = a * a
        var lo = _ONE + u + p // (2 * _ONE - min(u, Int128(0)))
        var d = 2 * _ONE - max(u, Int128(0))
        var hi = _ONE + u + (p + d - 1) // d
        return RealInterval(_directed[False](lo, 0), _directed[True](hi, 0))
    var k = (a + (_LOG2 >> 1)) // _LOG2
    var r = a - k * _LOG2
    if f.sign < 0:
        k = -k
        r = -r
    var even, t = _exp_parts(abs(r))
    var y = even - t if r < 0 else even + t
    # Reduction costs at most |k| units and exp' is below two.
    return _bounds(y, 2 * abs(k) + 8, Int(k))


def interval_exp(x: RealInterval) -> RealInterval:
    """Enclose exp on x. Empty maps to empty, unbounded limits to 0 or +inf.

    Accept any closed interval. Return a new value with no mutation or
    retained storage. Constant worst-case time and space for binary64.
    """
    if x.is_empty():
        return x
    var first = _exp_point(x.lower())
    if x.lower() == x.upper():
        return first
    return RealInterval(first.lower(), _exp_point(x.upper()).upper())


def _odd_reciprocals[first: Int]() -> Array[Int128, 13]:
    var a = Array[Int128, 13](fill=0)
    for i in range(13):
        a[i] = _ONE // Int128(4 * i + first)
    return a^


def _fraction(n: Int128, d: Int128) -> Int128:
    # floor(n*Q/d) in two base-2^56 steps for 0 <= n < d < 2^55.
    var a = n << 56
    var b = a // d
    return (b << 56) + (((a - b * d) << 56) // d)


def _log_point(x: Float64) -> RealInterval:
    # Positive finite x. Normalize subnormals explicitly.
    var f = _Factor(x)
    var shift = Int(count_leading_zeros(f.mantissa)) - 11
    var n = Int128(f.mantissa) << Int128(shift)
    var k = Int128(f.shift - 1022 - shift)
    var d = Int128(1) << 52
    if n >= 3 * (d >> 1):
        d <<= 1
        k += 1
    # m=n/d is in [3/4,3/2), so |(m-1)/(m+1)| <= 1/5.
    var lo = k * _LOG2 + min(k, Int128(0))
    var hi = k * _LOG2 + max(k, Int128(0))
    if n != d:
        var t = _fraction(abs(n - d), n + d)
        var u = _product(t, t)
        comptime ce = _odd_reciprocals[1]()
        comptime co = _odd_reciprocals[3]()
        ref evens = global_constant[ce]()
        ref odds = global_constant[co]()
        var (even, odd) = _interleaved(_product(u, u), evens, odds)
        var v = 2 * _product(t, even + _product(u, odd))
        # All coefficients and nonnegative products were floored.
        if n > d:
            lo += v
            hi += v + 8
        else:
            lo -= v + 8
            hi -= v
    return RealInterval(_directed[False](lo, 0), _directed[True](hi, 0))


def interval_log(x: RealInterval) -> RealInterval:
    """Enclose natural log on the strictly positive part of x.

    Empty or nonpositive inputs yield empty. When positive arguments
    approach zero the lower limit is -inf. The upper limit is +inf for
    unbounded input above. No mutation or retained storage. Constant
    worst-case time and space for binary64.
    """
    if x.upper() <= 0:
        return RealInterval()
    var top = inf[.float64]()
    var low = -top
    if x.lower() > 0:
        var first = _log_point(x.lower())
        if x.lower() == x.upper():
            return first
        low = first.lower()
    if x.upper() == top:
        return RealInterval(low, top)
    return RealInterval(low, _log_point(x.upper()).upper())


# The tests recover both constants independently from Machin's identity.
comptime _HALF_PI = Int128(0x1921FB54442D18469898CC51701B8)


def _reciprocal_quarter() -> Array[UInt64, 22]:
    # floor(2^1280 * 2/pi), least significant word first.
    return [
        0xF0CFBC209AF4361D,
        0x56033046FC7B6BAB,
        0x6BFB5FB11F8D5D08,
        0x3D0739F78A5292EA,
        0x7527BAC7EBE5F17B,
        0x4F463F669E5FEA2D,
        0x6D367ECF27CB09B7,
        0xEF2F118B5A0A6D1F,
        0x1FF897FFDE05980F,
        0x9C845F8BBDF9283B,
        0x3991D639835339F4,
        0xE99C7026B45F7E41,
        0xE88235F52EBB4484,
        0xFE1DEB1CB129A73E,
        0x06492EEA09D1921C,
        0xB7246E3A424DD2E0,
        0xFE5163ABDEBBC561,
        0xDB6295993C439041,
        0xFC2757D1F534DDC0,
        0xA2F9836E4E441529,
        0,
        0,  # Pad for the top of a shifted product.
    ]


comptime _TWO_OVER_PI = _reciprocal_quarter()


@fieldwise_init
struct _Phase(ImplicitlyCopyable):
    # Nearest quarter turn modulo eight and reduced radians.
    # Use 2^-144 units near a quarter turn, 2^-112 elsewhere.
    var quarter: Int
    var remainder: Int128
    var fine: Bool


def _window(p: Array[UInt64, 4], shift: Int) -> UInt128:
    # Low 128 bits of the product after a right shift.
    var j = shift >> 6
    var r = shift & 63
    var window = UInt128(p[j]) | (UInt128(p[j + 1]) << 64)
    window >>= UInt128(r)
    if r:
        window |= UInt128(p[j + 2]) << UInt128(128 - r)
    return window


def _reduce(x: Float64) -> _Phase:
    var a = abs(x)
    if a < _SMALL:
        # Tiny points use separate bounds. Keep zero as a possible
        # critical point when scanning an interval endpoint.
        return _Phase(0, 0, False)
    var f = _Factor(x)
    if a <= 0.75:
        return _Phase(
            0, Int128(f.sign * Int(f.mantissa)) << Int128(f.shift - 962), False
        )

    ref c = global_constant[_TWO_OVER_PI]()
    # Read a 160-bit slice plus space for the offset within a word.
    # Keep one extra product limb below it. The discarded part
    # contributes less than 2^-11 of even the finer unit.
    var shift = 1280 + 1074 - f.shift - 144
    var first = shift >> 6  # 2 through 18
    var m = UInt128(f.mantissa)
    var carry = (UInt128(c[first - 1]) * m) >> 64
    var p = Array[UInt64, 4](fill=0)
    comptime for i in range(4):
        var w = UInt128(c[first + i]) * m + carry
        p[i] = UInt64(w)
        carry = w >> 64
    var offset = shift & 63
    var window = _window(p, offset + 32)
    var scaled = Int128(window & UInt128(8 * _ONE - 1))
    var q = (scaled + (_ONE >> 1)) >> 112
    var delta = scaled - q * _ONE
    # A tiny residual needs more relative precision. Removing 32
    # fewer low bits makes the unit 2^-144. Each integer quarter
    # then vanishes modulo 2^128 and the signed fraction fits.
    var fine = abs(delta) < (_ONE >> 49)
    if fine:
        delta = bitcast[.int128](_window(p, offset))
    var reduced = _product(abs(delta), _HALF_PI)
    if (delta < 0) != (x < 0):
        reduced = -reduced
    return _Phase((Int(q) * f.sign) & 7, reduced, fine)


def _coefficients[even: Bool]() -> Array[Int128, 15]:
    var a = Array[Int128, 15](fill=0)
    var factorial = Int128(1)
    for j in range(30):
        if j > 1:
            factorial *= Int128(j)
        if ((j & 1) == 0) == even:
            a[j >> 1] = _ONE // factorial
    return a^


def _reduced_series[even: Bool](a: Int128) -> Int128:
    # Nonnegative alternating suffixes on [0,pi/4].
    comptime table = _coefficients[even]()
    ref c = global_constant[table]()
    var z = _product(a, a)
    var y = c[14]
    for j in range(13, -1, -1):
        y = c[j] - _product(z, y)
    comptime if even:
        return y
    else:
        return _product(a, y)


def _trig_point[cosine: Bool](x: Float64, p: _Phase) -> RealInterval:
    if abs(x) <= Float64(1) / Float64(1 << 27):
        if x == 0:
            return RealInterval(Float64(1 if cosine else 0))
        var a = Float64(1) if cosine else abs(x)
        var small = RealInterval(nextafter(a, Float64(0)), a)
        return -small if not cosine and x < 0 else small

    var q = (p.quarter + Int(cosine)) & 3
    if p.fine:
        # The true residual is below 2^-48 in magnitude. Its cubic
        # correction is less than one unit and cosine rounds near one.
        var bound: RealInterval
        if q & 1:
            bound = RealInterval(nextafter(Float64(1), Float64(0)), 1)
        else:
            bound = _bounds(p.remainder, 5, -32)
        return -bound if q >= 2 else bound
    var a = abs(p.remainder)
    var y: Int128
    if q & 1:
        y = _reduced_series[True](a)
    else:
        y = _reduced_series[False](a)
        if p.remainder < 0:
            y = -y
    if q >= 2:
        y = -y
    return _bounds(y, 16).intersection(RealInterval(-1, 1))


def _trig[cosine: Bool](x: RealInterval) -> RealInterval:
    if x.is_empty():
        return x
    var a = x.lower()
    var b = x.upper()
    if b - a >= 7:
        return RealInterval(-1, 1)
    var left = _reduce(a)
    var result = _trig_point[cosine](a, left)
    if a == b:
        return result
    var right = _reduce(b)
    result = result.hull(_trig_point[cosine](b, right))

    # Width below seven radians gives at most five quarter-turn
    # steps. Include each possible extremum on the closed interval.
    var steps = (right.quarter - left.quarter) & 7
    for i in range(steps + 1):
        if i == 0 and left.remainder > 4:
            continue
        if i == steps and right.remainder < -4:
            continue
        var q = (left.quarter + i + Int(cosine)) & 3
        if q & 1:
            result = result.hull(RealInterval(Float64(1 if q == 1 else -1)))
    return result


def interval_sin(x: RealInterval) -> RealInterval:
    """Enclose sine in radians, including all interior extrema.

    Accept any interval. Return empty for empty and [-1,1] for unbounded
    input. No mutation or retained storage. Constant worst-case time and
    space for binary64, including huge finite arguments.
    """
    return _trig[False](x)


def interval_cos(x: RealInterval) -> RealInterval:
    """Enclose cosine in radians, including all interior extrema.

    Accept any interval. Return empty for empty and [-1,1] for unbounded
    input. No mutation or retained storage. Constant worst-case time and
    space for binary64, including huge finite arguments.
    """
    return _trig[True](x)


# Above zero and below this cutoff the cubic correction is smaller
# than a single binary64 spacing, including at the subnormal boundary.
comptime _CUBIC_CUTOFF = Float64(1) / Float64(1 << 28)


@fieldwise_init
struct _Hyperbolic(ImplicitlyCopyable):
    """Common fixed-point scale and absolute error for sinh and cosh."""

    var odd: Int128
    var even: Int128
    var error: Int128
    var scale: Int


def _hyperbolic(x: Float64) -> _Hyperbolic:
    # _CUBIC_CUTOFF <= x < 1024, exactly representable at scale Q.
    var f = _Factor(x)
    var a = Int128(f.mantissa) << Int128(f.shift - 962)
    if a < (_ONE >> 1):
        var even, odd = _exp_parts(a)
        return _Hyperbolic(odd, even, 16, 0)
    var k = (a + (_LOG2 >> 1)) // _LOG2
    var r = a - k * _LOG2
    var even, odd = _exp_parts(abs(r))
    if r < 0:
        odd = -odd
    # In units of 2^(k-1)/Q the two exponentials have coefficients
    # Q*exp(r) and Q*exp(-r)/2^(2k). Discard sub-unit corrections.
    var larger = even + odd
    var smaller = (even - odd) >> (k + k) if k < 57 else Int128(0)
    return _Hyperbolic(
        larger - smaller, larger + smaller, 4 * k + 20, Int(k) - 1
    )


@inline(.always)
def _odd_image(
    x: RealInterval, point: Some[def(Float64) -> RealInterval]
) -> RealInterval:
    # Apply an odd increasing function via its nonnegative half.
    if x.is_empty():
        return x
    var a = x.lower()
    var b = x.upper()
    var left = point(abs(a))
    var right = left if abs(a) == abs(b) else point(abs(b))
    return RealInterval(
        -left.upper() if a < 0 else left.lower(),
        -right.lower() if b < 0 else right.upper(),
    )


def _sinh_point(x: Float64) -> RealInterval:
    if x == 0:
        return RealInterval(0)
    if x < _CUBIC_CUTOFF:
        return RealInterval(x, nextafter(x, inf[.float64]()))
    if x >= 1024:
        return RealInterval(Float64.max_finite, inf[.float64]())
    var h = _hyperbolic(x)
    return _bounds(h.odd, h.error, h.scale)


def interval_sinh(x: RealInterval) -> RealInterval:
    """Enclose sinh on any closed interval, preserving empty input.

    Return a new interval. Unbounded ends map to infinite limits.
    No mutation or retained storage. Constant worst-case time and space.
    """
    return _odd_image(x, _sinh_point)


def _cosh_point(x: Float64) -> RealInterval:
    if x == 0:
        return RealInterval(1)
    if x < _CUBIC_CUTOFF:
        return RealInterval(1, nextafter(Float64(1), inf[.float64]()))
    if x >= 1024:
        return RealInterval(Float64.max_finite, inf[.float64]())
    var h = _hyperbolic(x)
    return _bounds(h.even, h.error, h.scale)


def interval_cosh(x: RealInterval) -> RealInterval:
    """Enclose cosh on any closed interval, preserving empty input.

    Include the exact minimum one if zero belongs to x. An unbounded
    argument gives an infinite upper limit. Return a new interval with
    no mutation or retained storage. Constant worst-case time and space.
    """
    if x.is_empty():
        return x
    var a = x.lower()
    var b = x.upper()
    var near = max(a, -b, Float64(0))
    var far = max(-a, b)
    var hi = _cosh_point(far)
    if near == far:
        return hi
    return RealInterval(_cosh_point(near).lower(), hi.upper())


@inline(.always)
def _reciprocal_fixed(d: Int128) -> Int128:
    # Q <= d < 2Q. The first quotient has about 61 useful bits.
    # One Newton correction leaves less than four fixed-point units.
    var r = ((Int128(1) << 124) // (d >> 50)) << 50
    return _product(r, 2 * _ONE - _product(r, d))


def _tanh_point(x: Float64) -> RealInterval:
    if x == 0:
        return RealInterval(0)
    if x < _CUBIC_CUTOFF:
        return RealInterval(nextafter(x, Float64(0)), x)
    if x >= 20:
        return RealInterval(nextafter(Float64(1), Float64(0)), 1)
    var h = _hyperbolic(x)
    # The common scale cancels. Normalize the approximate denominator
    # to [Q,2Q) before forming the quotient.
    var shift = Int128(h.even < _ONE)
    var inverse = _reciprocal_fixed(h.even << shift)
    var y = _product(h.odd << shift, inverse)
    return _bounds(y, 4 * h.error + 12)


def interval_tanh(x: RealInterval) -> RealInterval:
    """Enclose tanh on any closed interval, preserving empty input.

    Include the limits -1 and 1 at unbounded ends. No mutation or
    retained storage. Constant worst-case time and space. Return by value.
    """
    return _odd_image(x, _tanh_point)


# floor(Q * tan(pi/8)) = floor(Q * (sqrt(2) - 1)).
comptime _TAN_EIGHTH = Int128(0x6A09E667F3BCC908B2FB1366EA95)


def _atan_reduced(a: Int128) -> Int128:
    # Split the series at degree 51 into positive Horner chains
    # at z^2=a^4. Both chains use the same odd divisors as log.
    comptime ce = _odd_reciprocals[1]()
    comptime co = _odd_reciprocals[3]()
    ref evens = global_constant[ce]()
    ref odds = global_constant[co]()
    var z = _product(a, a)
    var even, odd = _interleaved(_product(z, z), evens, odds)
    return _product(a, even - _product(z, odd))


def _atan_point(x: Float64) -> RealInterval:
    if x == 0:
        return RealInterval(0)
    if x < _CUBIC_CUTOFF:
        return RealInterval(nextafter(x, Float64(0)), x)
    if x >= Float64(1 << 56):
        # The distance to the limiting angle is at most 1/x.
        return _bounds(_HALF_PI, (Int128(1) << 56) + 1)
    if x == 1:
        return _bounds(_HALF_PI >> 1, 1)
    var f = _Factor(x)
    var a: Int128
    if x > 1:
        var significand = Int128(f.mantissa) << 60
        a = _reciprocal_fixed(significand) >> Int128(f.shift - 1022)
    else:
        a = Int128(f.mantissa) << Int128(f.shift - 962)
    # Center around 0, pi/8 or pi/4, keeping the remaining
    # tangent near zero. The sign of the correction is explicit.
    var base = Int128(0)
    var reverse = False
    if a > (_ONE * 2) // 3:
        base = _HALF_PI >> 1
        reverse = True
        a = _product(_ONE - a, _reciprocal_fixed(_ONE + a))
    elif a > _ONE // 5:
        base = _HALF_PI >> 2
        reverse = a < _TAN_EIGHTH
        var divisor = _ONE + _product(a, _TAN_EIGHTH)
        a = _product(abs(a - _TAN_EIGHTH), _reciprocal_fixed(divisor))
    var correction = _atan_reduced(a)
    var y = base - correction if reverse else base + correction
    if x > 1:
        y = _HALF_PI - y
    return _bounds(y, 48)


def interval_atan(x: RealInterval) -> RealInterval:
    """Enclose atan in radians, preserving empty input.

    Any closed interval is accepted, with limits -pi/2 and pi/2 at
    unbounded ends. Return by value, retaining no storage and changing
    no inputs. Constant worst-case time and space for binary64.
    """
    return _odd_image(x, _atan_point)
