"""All real roots through degree four. See docs/real-roots.md."""

from std.collections import Array
from std.math import isfinite, iota
from std.memory import bitcast
from ._root_dyadic import _Dyadic


enum PolynomialRootError(Equatable, ImplicitlyCopyable, Writable):
    """The input or the whole real multiset cannot be represented."""

    case nonfinite_coefficient
    case zero_polynomial
    case out_of_range


struct _Poly(Copyable, Movable):
    # Ascending powers. Zero is allowed only as a temporary remainder.
    var c: List[_Dyadic]
    var center: Array[Float64, 5]

    def __init__(out self, var coefficients: List[_Dyadic]):
        self.c = coefficients^
        self.center = {fill = 0}
        while self.c and not self.c[self.degree()].sign:
            _ = self.c.pop()
        if self.c:
            var top = self.c[self.degree()].base
            for value in self.c:
                if value.sign:
                    top = max(top, value.base + len(value.words) - 1)
            for i in range(len(self.c)):
                self.center[i] = self.c[i].scaled(top)

    def degree(self) -> Int:
        return len(self.c) - 1

    def derivative(self) -> Self:
        var c = List[_Dyadic]()
        for i in range(1, len(self.c)):
            c.append(self.c[i].product(_Dyadic(Float64(i))))
        return Self(c^)

    def negative_remainder(self, divisor: Self) -> Self:
        # Positive pseudoscaling preserves the sign of a Sturm remainder.
        var r = self.c.copy()
        var d = divisor.degree()
        var scale = divisor.c[d].copy()
        var direction = -scale.sign
        scale.sign = 1
        while len(r) > d:
            var lead = r.pop()
            var shift = len(r) - d
            for i in range(len(r)):
                var value = r[i].product(scale)
                if i >= shift:
                    value = value.plus(
                        lead.product(divisor.c[i - shift]), direction
                    )
                r[i] = value^
            while r and not r[len(r) - 1].sign:
                _ = r.pop()
        for i in range(len(r)):
            r[i].sign = -r[i].sign
        return Self(r^)

    def signs(self, x: _Dyadic) -> Tuple[Int, Int]:
        """Left and right limiting signs, including at a multiple zero."""
        if not x.sign:
            var i = 0
            while not self.c[i].sign:
                i += 1
            var sign = self.c[i].sign
            return (-sign if i % 2 else sign), sign
        var y = self.c[self.degree()].copy()
        for i in reversed(range(self.degree())):
            y = y.product(x).plus(self.c[i])
        if y.sign:
            return y.sign, y.sign
        # The first nonzero Taylor coefficient determines both signs.
        var p = self.derivative()
        var parity = -1
        while True:
            y = p.c[p.degree()].copy()
            for i in reversed(range(p.degree())):
                y = y.product(x).plus(p.c[i])
            if y.sign:
                return parity * y.sign, y.sign
            parity = -parity
            p = p.derivative()

    def right[
        width: Int
    ](
        self,
        x: SIMD[DType.float64, width],
        arg: SIMD[DType.float64, width],
        active: SIMD[DType.bool, width],
    ) -> SIMD[DType.int, width]:
        """Filter well-separated signs, then resolve uncertain lanes exactly."""
        comptime V = SIMD[DType.float64, width]
        comptime I = SIMD[DType.int, width]
        var d = self.degree()
        if not d:
            return I(self.c[0].sign)
        var reverse = abs(x).gt(1)
        var value = reverse.select(V(self.center[0]), V(self.center[d]))
        var norm = abs(value)
        for i in reversed(range(d)):
            var c = reverse.select(V(self.center[d - i]), V(self.center[i]))
            value = value * arg + c
            norm = norm * abs(arg) + abs(c)
        # Allow 32 unit roundoffs for conversion, Horner evaluation and
        # reciprocation, plus an absolute floor for tiny discarded terms.
        var bound = norm * V(bitcast[.float64](UInt64(1023 - 48) << 52)) + V(
            bitcast[.float64](UInt64(1023 - 930) << 52)
        )
        if d % 2:
            value = x.lt(-1).select(-value, value)
        var signs = value.gt(bound).select(
            I(1), value.lt(-bound).select(I(-1), I(0))
        )
        var uncertain = signs.eq(0) & active
        if uncertain.reduce_or():
            comptime for lane in range(width):
                if uncertain[lane]:
                    signs[lane] = self.signs(_Dyadic(x[lane]))[1]
        return signs


def _chain(var polynomial: _Poly) -> List[_Poly]:
    """Concatenate Sturm chains at their common nonconstant gcd."""
    var sequence = List[_Poly]()
    sequence.append(polynomial^)
    while sequence[len(sequence) - 1].degree() > 0:
        var derivative = sequence[len(sequence) - 1].derivative()
        sequence.append(derivative^)
        while sequence[len(sequence) - 1].degree() > 0:
            var last = len(sequence) - 1
            var r = sequence[last - 1].negative_remainder(sequence[last])
            if r.degree() < 0:
                break
            sequence.append(r^)
    return sequence^


def _infinity(sequence: List[_Poly], negative: Bool) -> Int:
    var changes = 0
    var prev = 0
    for p in sequence:
        var sign = p.c[p.degree()].sign
        if negative and p.degree() % 2:
            sign = -sign
        changes += Int(sign * prev < 0)
        prev = sign
    return changes


def _limits(sequence: List[_Poly], initial: Int, x: _Dyadic) -> Tuple[Int, Int]:
    # Root counts strictly below and at or below x, with multiplicity.
    var left = initial
    var right = initial
    var prev_l = 0
    var prev_r = 0
    for p in sequence:
        var signs = p.signs(x)
        left -= Int(signs[0] * prev_l < 0)
        right -= Int(signs[1] * prev_r < 0)
        prev_l = signs[0]
        prev_r = signs[1]
    return left, right


comptime _ZERO = UInt64(1) << 63
comptime _FIRST = _ZERO - UInt64(0x7FEFFFFFFFFFFFFF)
comptime _LAST = _ZERO + UInt64(0x7FEFFFFFFFFFFFFF)


def _value[
    width: Int
](key: SIMD[DType.uint64, width]) -> SIMD[DType.float64, width]:
    # A monotone key for every finite value, with a single zero.
    comptime U = SIMD[DType.uint64, width]
    var zero = U(_ZERO)
    var bits = key.lt(zero).select((zero - key) | zero, key - zero)
    return bitcast[.float64, width](bits)


def _nearest(
    sequence: List[_Poly], initial: Int, rank: Int, key: UInt64
) -> Float64:
    # key is the least binary64 value >= the root of this rank.
    var high = _value[1](key)
    if key == _FIRST:
        return high
    var low = _value[1](key - 1)
    var middle = _Dyadic(low).plus(_Dyadic(high)).product(_Dyadic(0.5))
    var counts = _limits(sequence, initial, middle)
    if rank < counts[0] or (rank < counts[1] and key & 1):
        return low
    return high


def _isolate[
    width: Int
](var polynomial: _Poly) raises PolynomialRootError -> List[Float64]:
    comptime assert width in (1, 2, 4), "root isolation width must be 1, 2 or 4"
    if polynomial.degree() < 0:
        raise PolynomialRootError.zero_polynomial
    var sequence = _chain(polynomial^)
    var initial = _infinity(sequence, True)
    var count = initial - _infinity(sequence, False)
    var roots = List[Float64](capacity=count)
    if not count:
        return roots^
    # For a leading word within 14 of the largest coefficient,
    # Cauchy's bound is below 1 + 2**960. Check the extremes otherwise.
    ref first_poly = sequence[0]
    ref leading = first_poly.c[first_poly.degree()]
    var top = leading.base + len(leading.words)
    var wide = False
    for term in first_poly.c:
        if term.sign and term.base + len(term.words) - top > 14:
            wide = True
    if wide and (
        _limits(sequence, initial, _Dyadic(_value[1](_FIRST)))[0]
        or _limits(sequence, initial, _Dyadic(_value[1](_LAST)))[1] < count
    ):
        raise PolynomialRootError.out_of_range
    comptime U = SIMD[DType.uint64, width]
    comptime I = SIMD[DType.int, width]
    for first in range(0, count, width):
        var ranks = iota[DType.int, width](first)
        var high = U(_LAST)
        var low = ranks.lt(count).select(U(_FIRST), high)
        while low.lt(high).reduce_or():
            var mid = low + ((high - low) >> 1)
            # Finished lanes have no sign to compute. In particular,
            # 1/max_float in an unused tail lane is subnormal and can
            # slow down every division in the group. Use zero instead.
            var active = low.lt(high)
            var x = _value[width](active.select(mid, U(_ZERO)))
            # For |x| > 1, use the reversed polynomial at 1/x.
            # Keeping the argument within [-1,1] bounds Horner intermediates.
            comptime V = SIMD[DType.float64, width]
            var reverse = abs(x).gt(1)
            var arg = reverse.select(V(1) / reverse.select(x, V(1)), x)
            var prev = I(0)
            var n = I(initial)
            for p in sequence:
                var sign = p.right[width](x, arg, active)
                n -= (sign * prev).lt(0).select(I(1), I(0))
                prev = sign
            var move_high = n.gt(ranks)
            high = move_high.select(mid, high)
            low = (move_high | ~active).select(low, mid + 1)
        for lane in range(min(width, count - first)):
            roots.append(_nearest(sequence, initial, first + lane, high[lane]))
    return roots^


def _solve[
    n: Int, //, width: Int
](c: Array[Float64, n]) raises PolynomialRootError -> List[Float64]:
    var coefficients = List[_Dyadic](capacity=n)
    for i in reversed(range(n)):
        if not isfinite(c[i]):
            raise PolynomialRootError.nonfinite_coefficient
        coefficients.append(_Dyadic(c[i]))
    return _isolate[width](_Poly(coefficients^))


def cubic_roots[
    width: Int = 1
](
    a: Float64,
    b: Float64,
    c: Float64,
    d: Float64,
) raises PolynomialRootError -> List[Float64]:
    """Return all real roots of ax³+bx²+cx+d in ascending order.

    Finite coefficients are exact. Include multiplicities, rounding each
    root to nearest binary64, ties to even, with a single positive zero.
    Leading zeros reduce degree. Return an owned empty list for no real
    roots. Reject nonfinite input, the zero polynomial or any exact real
    root outside the finite range. No input mutation. At most 64 search
    steps per group of 1, 2 or 4 ranks. For fixed degree and precision,
    bounded work and scratch, including exact fallback.
    """
    var terms: Array[Float64, 4] = [a, b, c, d]
    return _solve[width](terms)


def quartic_roots[
    width: Int = 1
](
    a: Float64,
    b: Float64,
    c: Float64,
    d: Float64,
    e: Float64,
) raises PolynomialRootError -> List[Float64]:
    """Return all real roots of ax⁴+bx³+cx²+dx+e in ascending order.

    Include multiplicities, rounded to nearest binary64, ties to even,
    with positive zero. Treat finite inputs as exact and remove leading
    zeros. Reject nonfinite input, the zero polynomial or any exact real
    root outside the finite range. No input mutation. The result owns its
    storage and may be empty. At most 64 search steps per group of 1, 2
    or 4 ranks. Work and scratch are bounded for this degree and format.
    """
    var terms: Array[Float64, 5] = [a, b, c, d, e]
    return _solve[width](terms)
