"""Owned, normalized polynomial coefficients with explicit arithmetic policy."""

from std.collections import ImmSpan, Span
from std.math import isfinite
from std.sys import size_of
from ._modular_transform import (
    _MAX_TRANSFORM,
    _ModularTransform,
    _PRIME,
    _mod_add,
    _mod_multiply,
)

# Coefficients in the shorter factor where transforms beat the double loop.
comptime _TRANSFORM_TERMS = 96
comptime _SPLIT_TRANSFORM_TERMS = 256
# Terms in the divisor and quotient where Newton division beats long division.
comptime _DIVISION_TERMS = 768
# Terms in the shorter operand where half-gcds beat Euclid's algorithm.
comptime _HALF_GCD_TERMS = 6000


def _direct_product[
    R: PolynomialRing
](a: ImmSpan[R.Value, _], b: ImmSpan[R.Value, _]) raises -> List[R.Value]:
    # The caller checks that the result length fits.
    if not len(a) or not len(b):
        return List[R.Value]()
    var result = List[R.Value](length=len(a) + (len(b) - 1), fill=R.zero())
    for i in range(len(a)):
        for j in range(len(b)):
            var product = R.multiply(a[i], b[j])
            result[i + j] = R.add(result[i + j], product)
    return result^


def _residue_block[
    split: Bool
](
    a: ImmSpan[UInt64, _],
    b: ImmSpan[UInt64, _],
    modulus: UInt64,
    transform: _ModularTransform,
) -> List[UInt64]:
    var n = transform.size

    def load(
        x: ImmSpan[UInt64, _], shift: UInt64, mask: UInt64
    ) {imm} -> List[UInt64]:
        var values = List[UInt64](length=n, fill=0)
        for i in range(len(x)):
            values[i] = (x[i] >> shift) & mask
        transform.forward(values)
        return values^

    comptime if split:
        # x = x0 + 2^16 x1. With at most 2^31 terms every sum below is at
        # most 2^32 (2^16-1)^2 < p, including the two middle products.
        var a0 = load(a, 0, 0xFFFF)
        var a1 = load(a, 16, UInt64.max)
        var b0 = load(b, 0, 0xFFFF)
        var b1 = load(b, 16, UInt64.max)
        for i in range(n):
            var low = _mod_multiply(a0[i], b0[i])
            var middle = _mod_add(
                _mod_multiply(a0[i], b1[i]), _mod_multiply(a1[i], b0[i])
            )
            a1[i] = _mod_multiply(a1[i], b1[i])
            a0[i] = low
            b0[i] = middle
        transform.inverse(a0)
        transform.inverse(b0)
        transform.inverse(a1)
        for i in range(n):
            var high = ((a1[i] % modulus) << 32) % modulus
            var middle = (b0[i] % modulus) << 16
            a0[i] = (a0[i] % modulus + middle + high) % modulus
        return a0^
    else:
        var x = load(a, 0, UInt64.max)
        var y = load(b, 0, UInt64.max)
        for i in range(n):
            x[i] = _mod_multiply(x[i], y[i])
        transform.inverse(x)
        if modulus != _PRIME:
            for i in range(n):
                x[i] %= modulus
        return x^


def _residue_product[
    split: Bool
](a: ImmSpan[UInt64, _], b: ImmSpan[UInt64, _], modulus: UInt64) -> List[
    UInt64
]:
    # Require 1 <= len(a) <= len(b), canonical residues and len(a) <= 2^29.
    # Either modulus is the transform prime, or it is below 2^32 and exact
    # coefficients of a product stay below that prime once split.
    # Cut a long factor so transforms have O(len(a)) terms.
    var width = len(b) if len(b) <= 4 * len(a) else 3 * len(a)
    var transform = _ModularTransform(len(a) + width - 1)
    var result = List[UInt64](length=len(a) + len(b) - 1, fill=0)
    for start in range(0, len(b), width):
        var block = b[start : min(start + width, len(b))]
        var part = _residue_block[split](a, block, modulus, transform)
        for i in range(len(a) + len(block) - 1):
            var gap = modulus - part[i]
            var old = result[start + i]
            result[start + i] = old - gap if old >= gap else old + part[i]
    return result^


def _largest_magnitude(values: ImmSpan[Int64, _]) -> UInt128:
    var result = UInt128(0)
    for value in values:
        result = max(result, UInt128(abs(SIMD[.int128, 1](value))))
    return result


def _signed_residues(values: ImmSpan[Int64, _]) -> List[UInt64]:
    var result = List[UInt64](capacity=len(values))
    for value in values:
        result.append(
            UInt64(value) if value
            >= 0 else _PRIME - (UInt64(0) - UInt64(value))
        )
    return result^


trait PolynomialRing:
    """Coefficient policy with zero and ring operations.

    Exact policies obey the ring laws on representable results. Rounded
    policies document their arithmetic. Call normalize on external inputs.
    Each operation on canonical inputs returns a canonical owned value
    or raises. The zero predicate must be exact for those representations.
    """

    comptime Value: Copyable & Deinitable

    @staticmethod
    def validate():
        """Check optional compile-time constraints, even for empty input."""
        return

    @staticmethod
    def zero() -> Self.Value:
        ...

    @staticmethod
    def is_zero(value: Self.Value) -> Bool:
        ...

    @staticmethod
    def normalize(value: Self.Value) raises -> Self.Value:
        ...

    @staticmethod
    def add(a: Self.Value, b: Self.Value) raises -> Self.Value:
        ...

    @staticmethod
    def subtract(a: Self.Value, b: Self.Value) raises -> Self.Value:
        ...

    @staticmethod
    def multiply(a: Self.Value, b: Self.Value) raises -> Self.Value:
        ...

    @staticmethod
    def convolve(
        a: ImmSpan[Self.Value, _], b: ImmSpan[Self.Value, _]
    ) raises -> List[Self.Value]:
        """Multiply canonical coefficient lists of n and m terms.

        Return all n+m-1 sums of products, or none if either is empty. The
        caller ensures that this length is representable. The default adds the nm products
        in order. A ring may override it with an equivalent faster method.
        """
        return _direct_product[Self](a, b)


struct CheckedIntPolynomialRing(PolynomialRing):
    """Int64 coefficients. Reject any unrepresentable intermediate result."""

    comptime Value = Int64
    comptime _Wide = SIMD[.int128, 1]

    @staticmethod
    def zero() -> Int64:
        return 0

    @staticmethod
    def is_zero(value: Int64) -> Bool:
        return value == 0

    @staticmethod
    def normalize(value: Int64) raises -> Int64:
        return value

    @staticmethod
    def _narrow(value: Self._Wide) raises -> Int64:
        if value < Self._Wide(Int64.min) or value > Self._Wide(Int64.max):
            raise Error("polynomial coefficient overflow")
        return Int64(value)

    @staticmethod
    def add(a: Int64, b: Int64) raises -> Int64:
        return Self._narrow(Self._Wide(a) + Self._Wide(b))

    @staticmethod
    def subtract(a: Int64, b: Int64) raises -> Int64:
        return Self._narrow(Self._Wide(a) - Self._Wide(b))

    @staticmethod
    def multiply(a: Int64, b: Int64) raises -> Int64:
        return Self._narrow(Self._Wide(a) * Self._Wide(b))

    @staticmethod
    def convolve(
        a: ImmSpan[Int64, _], b: ImmSpan[Int64, _]
    ) raises -> List[Int64]:
        """Multiply in O(m log n) for m >= n terms if no sum can overflow.

        The condition is n max|a| max|b| < 2^63 - 2^31. Otherwise use the
        O(nm) checked loop, which raises on the first overflow.
        """
        var terms = min(len(a), len(b))
        if not _TRANSFORM_TERMS <= terms <= _MAX_TRANSFORM // 8:
            return _direct_product[Self](a, b)
        var bound = _largest_magnitude(a) * _largest_magnitude(b)
        comptime limit = UInt128(_PRIME // 2)
        if bound > limit or bound * UInt128(terms) > limit:
            return _direct_product[Self](a, b)
        # Signed sums in [-p/2, p/2] are determined by their residue.
        var x = _signed_residues(a)
        var y = _signed_residues(b)
        if len(x) > len(y):
            swap(x, y)
        var sums = _residue_product[False](Span(x), Span(y), _PRIME)
        var result = List[Int64](capacity=len(sums))
        for value in sums:
            result.append(
                Int64(value) if value <= _PRIME // 2 else -Int64(_PRIME - value)
            )
        return result^


struct FloatPolynomialRing(PolynomialRing):
    """Finite Float64 arithmetic, with either signed zero normalized to +0.

    Reject nonfinite inputs and results. Underflow rounds normally. Use
    separate multiplication and addition with --fp-mode contract=off.
    """

    comptime Value = Float64

    @staticmethod
    def zero() -> Float64:
        return 0

    @staticmethod
    def is_zero(value: Float64) -> Bool:
        return value == 0

    @staticmethod
    def normalize(value: Float64) raises -> Float64:
        if not isfinite(value):
            raise Error("nonfinite polynomial coefficient")
        return 0.0 if value == 0 else value

    @staticmethod
    def add(a: Float64, b: Float64) raises -> Float64:
        return Self.normalize(a + b)

    @staticmethod
    def subtract(a: Float64, b: Float64) raises -> Float64:
        return Self.normalize(a - b)

    @staticmethod
    def multiply(a: Float64, b: Float64) raises -> Float64:
        return Self.normalize(a * b)


struct Polynomial[R: PolynomialRing](Copyable, Movable, Sized):
    """Owned coefficients in increasing power order, with no trailing zeros.

    The zero polynomial has no coefficients and degree -1. Copies own
    independent storage. Algebraic operations create new polynomials and
    leave the inputs unchanged, including on arithmetic failure. Costs
    count coefficient operations and assume constant-size values.
    """

    var _coefficients: List[Self.R.Value]

    def __init__(out self):
        """Create zero in O(1)."""
        Self.R.validate()
        self._coefficients = List[Self.R.Value]()

    def __init__(out self, coefficients: ImmSpan[Self.R.Value, _]) raises:
        """Copy and normalize n coefficients in O(n) time and storage.

        An empty span gives zero. No borrow survives construction.
        """
        Self.R.validate()
        self._coefficients = List[Self.R.Value](capacity=len(coefficients))
        for value in coefficients:
            self._coefficients.append(Self.R.normalize(value))
        self._trim()

    def _trim(mut self):
        while len(self) > 0 and Self.R.is_zero(
            self._coefficients[len(self) - 1]
        ):
            _ = self._coefficients.pop()

    def __len__(self) -> Int:
        """Return the number of logical coefficients in O(1)."""
        return len(self._coefficients)

    def degree(self) -> Int:
        """Return the degree, or -1 for zero, in O(1)."""
        return len(self) - 1

    def coefficient(self, index: Int) raises -> Self.R.Value:
        """Copy one coefficient in O(1). Reject negative indices.

        Return zero for indices above the degree, including on zero.
        """
        if index < 0:
            raise Error("negative polynomial coefficient index")
        if index >= len(self):
            return Self.R.zero()
        return self._coefficients[index].copy()

    def _combine[subtract_rhs: Bool](self, other: Self) raises -> Self:
        var result = Self()
        var common = min(len(self), len(other))
        result._coefficients.reserve(max(len(self), len(other)))
        for i in range(common):
            comptime if subtract_rhs:
                result._coefficients.append(
                    Self.R.subtract(
                        self._coefficients[i], other._coefficients[i]
                    )
                )
            else:
                result._coefficients.append(
                    Self.R.add(self._coefficients[i], other._coefficients[i])
                )
        for i in range(common, len(self)):
            result._coefficients.append(self._coefficients[i].copy())
        for i in range(common, len(other)):
            comptime if subtract_rhs:
                result._coefficients.append(
                    Self.R.subtract(Self.R.zero(), other._coefficients[i])
                )
            else:
                result._coefficients.append(other._coefficients[i].copy())
        result._trim()
        return result^

    def add(self, other: Self) raises -> Self:
        """Return self + other in O(max(n,m)) time and result space."""
        return self._combine[False](other)

    def subtract(self, other: Self) raises -> Self:
        """Return self - other in O(max(n,m)) time and result space."""
        return self._combine[True](other)

    def multiply(self, other: Self) raises -> Self:
        """Convolve nonzero inputs with R.convolve in O(n+m) space.

        For n <= m terms a prime field takes O(m log n) time. So do checked
        integers whose size rules out overflow. Every other case takes
        O(nm). A zero factor returns zero in O(1). Reject length or size
        overflow.
        """
        var result = Self()
        if len(self) == 0 or len(other) == 0:
            return result^
        if len(self) > Int.max - (len(other) - 1):
            raise Error("polynomial result length overflow")
        var count = len(self) + (len(other) - 1)
        if count > Int.max // max(1, size_of[Self.R.Value]()):
            raise Error("polynomial result storage overflow")
        result._coefficients = Self.R.convolve(
            Span(self._coefficients), Span(other._coefficients)
        )
        result._trim()
        return result^

    def evaluate(self, x: Self.R.Value) raises -> Self.R.Value:
        """Evaluate by Horner in O(n) time and O(1) scratch.

        Validate x even on the zero polynomial. Arithmetic follows R.
        """
        var point = Self.R.normalize(x)
        if len(self) == 0:
            return Self.R.zero()
        var value = self._coefficients[len(self) - 1].copy()
        for i in range(len(self) - 2, -1, -1):
            value = Self.R.add(
                Self.R.multiply(value, point), self._coefficients[i]
            )
        return value^


trait PolynomialField(PolynomialRing):
    """Exact field. Divide a by any nonzero b with exact cancellation."""

    @staticmethod
    def one() -> Self.Value:
        ...

    @staticmethod
    def divide(a: Self.Value, b: Self.Value) raises -> Self.Value:
        ...

    @staticmethod
    def division_cutoff() -> Int:
        """Fewest divisor and quotient terms for division by products.

        The default always uses long division. A field may return a smaller
        positive count if convolve is exact and faster than the double loop.
        """
        return Int.max

    @staticmethod
    def gcd_cutoff() -> Int:
        """Fewest terms in the shorter operand for a gcd by recursive halves.

        The default always uses Euclid's algorithm. A field may return a
        smaller positive count under the conditions of division_cutoff.
        """
        return Int.max


def _coefficient_prime(p: UInt64) -> Bool:
    if p < 2 or p > 4294967291:
        return False
    if p % 2 == 0:
        return p == 2
    var d = UInt64(3)
    while d * d <= p:
        if p % d == 0:
            return False
        d += 2
    return True


struct PrimePolynomialField[modulus: UInt64](
    PolynomialField,
):
    """Exact UInt64 residues for a compile-time prime up to 2^32 - 5.

    Normalize external coefficients once. All arithmetic inputs must be
    canonical residues in [0, modulus). The product of two such values
    fits UInt64. Division rejects zero and costs O(log modulus).
    """

    comptime Value = UInt64

    @staticmethod
    def validate():
        comptime assert _coefficient_prime(
            Self.modulus
        ), "coefficient modulus must be a prime at most 4294967291"

    @staticmethod
    def zero() -> UInt64:
        Self.validate()
        return 0

    @staticmethod
    def one() -> UInt64:
        Self.validate()
        return 1

    @staticmethod
    def is_zero(value: UInt64) -> Bool:
        Self.validate()
        return value == 0

    @staticmethod
    def normalize(value: UInt64) raises -> UInt64:
        Self.validate()
        return value % Self.modulus

    @staticmethod
    def add(a: UInt64, b: UInt64) raises -> UInt64:
        Self.validate()
        var total = a + b
        return total - Self.modulus if total >= Self.modulus else total

    @staticmethod
    def subtract(a: UInt64, b: UInt64) raises -> UInt64:
        Self.validate()
        return a - b if a >= b else a + Self.modulus - b

    @staticmethod
    def multiply(a: UInt64, b: UInt64) raises -> UInt64:
        Self.validate()
        return a * b % Self.modulus

    @staticmethod
    def convolve(
        a: ImmSpan[UInt64, _], b: ImmSpan[UInt64, _]
    ) raises -> List[UInt64]:
        """Multiply n and m >= n terms in O(m log n) time and O(m) space.

        Use number-theoretic transforms, and the O(nm) loop for few terms.
        """
        Self.validate()
        var terms = min(len(a), len(b))
        # Without splitting, sums must stay below the transform prime.
        comptime square = UInt128(Self.modulus - 1) * UInt128(Self.modulus - 1)
        var split = UInt128(terms) * square >= UInt128(_PRIME)
        var cutoff = _SPLIT_TRANSFORM_TERMS if split else _TRANSFORM_TERMS
        if not cutoff <= terms <= _MAX_TRANSFORM // 8:
            return _direct_product[Self](a, b)
        var x = a if len(a) <= len(b) else b
        var y = b if len(a) <= len(b) else a
        if split:
            return _residue_product[True](x, y, Self.modulus)
        return _residue_product[False](x, y, Self.modulus)

    @staticmethod
    def division_cutoff() -> Int:
        return _DIVISION_TERMS

    @staticmethod
    def gcd_cutoff() -> Int:
        return _HALF_GCD_TERMS

    @staticmethod
    def divide(a: UInt64, b: UInt64) raises -> UInt64:
        Self.validate()
        if b == 0:
            raise Error("division by zero coefficient")
        if b == 1:
            return a
        # Fermat's little theorem gives b^(-1) = b^(p-2).
        var result = a
        var factor = b
        var power = Self.modulus - 2
        while power != 0:
            if power & 1:
                result = result * factor % Self.modulus
            factor = factor * factor % Self.modulus
            power >>= 1
        return result


def _reversed_inverse[
    F: PolynomialField
](divisor: Polynomial[F], count: Int) raises -> List[F.Value]:
    # Newton iteration for g with g * f = 1 mod x^count, where f holds the
    # divisor's coefficients from the leading one down and
    # 1 <= count <= len(divisor). The precision doubles at each step.
    var f = List[F.Value](capacity=count)
    for i in range(count):
        f.append(divisor._coefficients[len(divisor) - 1 - i].copy())
    var g = List[F.Value](capacity=count)
    g.append(F.divide(F.one(), f[0]))
    while len(g) < count:
        var known = len(g)
        var size = min(2 * known, count)
        # f g = 1 + x^known e, and g - x^known e g has twice the precision.
        var product = F.convolve(Span(f)[:size], Span(g))
        var change = F.convolve(
            Span(product)[known:size], Span(g)[: size - known]
        )
        for i in range(size - known):
            g.append(F.subtract(F.zero(), change[i]))
    return g^


def _reduce_by_products[
    F: PolynomialField, //, keep_quotient: Bool
](mut remainder: Polynomial[F], divisor: Polynomial[F]) raises -> Polynomial[F]:
    # Require len(remainder) >= len(divisor) > 0. One inverse serves blocks
    # of at most len(divisor) quotient terms, from the highest down. The
    # leading terms of the remainder and the divisor determine each block.
    var steps = len(remainder) - len(divisor) + 1
    var width = min(steps, len(divisor))
    var inverse = _reversed_inverse(divisor, width)
    var quotient = Polynomial[F]()
    comptime if keep_quotient:
        quotient._coefficients = List[F.Value](length=steps, fill=F.zero())
    for start in range((steps - 1) // width * width, -1, -width):
        var count = min(width, steps - start)
        var length = len(remainder)
        var top = List[F.Value](capacity=count)
        for i in range(count):
            top.append(remainder._coefficients[length - 1 - i].copy())
        var reversed = F.convolve(Span(top), Span(inverse)[:count])
        var block = List[F.Value](capacity=count)
        for i in range(count - 1, -1, -1):
            block.append(reversed[i].copy())
        var product = F.convolve(Span(block), Span(divisor._coefficients))
        # The count leading terms cancel by the choice of the block.
        remainder._coefficients.shrink(length - count)
        for i in range(start, length - count):
            remainder._coefficients[i] = F.subtract(
                remainder._coefficients[i], product[i - start]
            )
        comptime if keep_quotient:
            for i in range(count):
                quotient._coefficients[start + i] = block[i].copy()
    remainder._trim()
    return quotient^


def _reduce_polynomial[
    F: PolynomialField, //, keep_quotient: Bool
](mut remainder: Polynomial[F], divisor: Polynomial[F]) raises -> Polynomial[F]:
    """Cancel leading terms in place. The caller guarantees a nonzero divisor.
    """
    var quotient = Polynomial[F]()
    if len(remainder) < len(divisor):
        return quotient^
    var steps = len(remainder) - len(divisor) + 1
    if min(steps, len(divisor)) >= F.division_cutoff():
        return _reduce_by_products[keep_quotient](remainder, divisor)
    comptime if keep_quotient:
        quotient._coefficients = List[F.Value](length=steps, fill=F.zero())
    var degree = len(divisor) - 1
    var inverse = F.divide(F.one(), divisor._coefficients[degree])
    for k in range(steps - 1, -1, -1):
        var top = k + degree
        if F.is_zero(remainder._coefficients[top]):
            continue
        var factor = F.multiply(remainder._coefficients[top], inverse)
        for j in range(len(divisor)):
            var term = F.multiply(factor, divisor._coefficients[j])
            remainder._coefficients[k + j] = F.subtract(
                remainder._coefficients[k + j], term
            )
        if not F.is_zero(remainder._coefficients[top]):
            raise Error("coefficient field failed exact cancellation")
        comptime if keep_quotient:
            quotient._coefficients[k] = factor^
    # The first factor is nonzero, so the quotient already has exact length.
    remainder._trim()
    return quotient^


def polynomial_divmod[
    F: PolynomialField
](dividend: Polynomial[F], divisor: Polynomial[F]) raises -> Tuple[
    Polynomial[F], Polynomial[F]
]:
    """Return exact quotient and remainder without changing either input.

    Require a nonzero divisor. For n >= m coefficients and k = n-m+1
    quotient terms, long division uses O(km) field operations. A prime field
    switches to Newton's method when s = min(k,m) reaches 768. That takes
    O(max(k,m)/s M(s)) time, where M(s) = O(s log s) is the time to multiply
    s terms. Owned space is O(n). A shorter dividend gives a zero quotient
    and an independent copy of the dividend in O(n+1).
    """
    if len(divisor) == 0:
        raise Error("polynomial division by zero")
    var remainder = dividend.copy()
    var quotient = _reduce_polynomial[True](remainder, divisor)
    return quotient^, remainder^


struct _Cofactors[F: PolynomialField](Movable):
    """Matrix with (x', y') = [a b; c d] (x, y) and determinant 1 or -1."""

    var a: Polynomial[Self.F]
    var b: Polynomial[Self.F]
    var c: Polynomial[Self.F]
    var d: Polynomial[Self.F]

    def __init__(out self) raises:
        var one = Polynomial[Self.F]()
        one._coefficients.append(Self.F.one())
        self.a = one.copy()
        self.b = Polynomial[Self.F]()
        self.c = Polynomial[Self.F]()
        self.d = one^

    def is_identity(self) -> Bool:
        # Every division step makes b nonzero.
        return len(self.b) == 0

    def then(mut self, var next: Self) raises:
        """Apply the matrix of a later reduction."""
        if next.is_identity():
            return
        var a = next.a.multiply(self.a).add(next.b.multiply(self.c))
        var b = next.a.multiply(self.b).add(next.b.multiply(self.d))
        var c = next.c.multiply(self.a).add(next.d.multiply(self.c))
        self.d = next.c.multiply(self.b).add(next.d.multiply(self.d))
        self.a = a^
        self.b = b^
        self.c = c^


def _slice_polynomial[
    F: PolynomialField
](x: Polynomial[F], start: Int, end: Int) raises -> Polynomial[F]:
    var result = Polynomial[F]()
    for i in range(start, min(end, len(x))):
        result._coefficients.append(x._coefficients[i].copy())
    result._trim()
    return result^


def _join_polynomial[
    F: PolynomialField
](var low: Polynomial[F], high: Polynomial[F], split: Int) raises -> Polynomial[
    F
]:
    # low + x^split high
    if len(high) == 0:
        return low^
    while len(low) < split + len(high):
        low._coefficients.append(F.zero())
    for i in range(len(high)):
        low._coefficients[split + i] = F.add(
            low._coefficients[split + i], high._coefficients[i]
        )
    low._trim()
    return low^


def _divide_step[
    F: PolynomialField, //, keep_matrix: Bool = True
](mut x: Polynomial[F], mut y: Polynomial[F], mut m: _Cofactors[F]) raises:
    # Replace (x, y) by (y, x mod y).
    var q = _reduce_polynomial[True](x, y)
    swap(x, y)
    comptime if keep_matrix:
        var c = m.a.subtract(q.multiply(m.c))
        var d = m.b.subtract(q.multiply(m.d))
        swap(m.a, m.c)
        swap(m.b, m.d)
        m.c = c^
        m.d = d^


def _reduce_top[
    F: PolynomialField
](mut x: Polynomial[F], mut y: Polynomial[F], split: Int) raises -> _Cofactors[
    F
]:
    # Reduce x and y by the matrix of their terms from split up. If its
    # results have degrees e >= half > f, its entries have degree at most
    # half, so the terms below split cannot reach degree split + half.
    var high = _slice_polynomial(x, split, len(x))
    var low = _slice_polynomial(y, split, len(y))
    var m = _half_gcd(high, low)
    if not m.is_identity():
        var x0 = _slice_polynomial(x, 0, split)
        var y0 = _slice_polynomial(y, 0, split)
        x = _join_polynomial(
            m.a.multiply(x0).add(m.b.multiply(y0)), high, split
        )
        y = _join_polynomial(m.c.multiply(x0).add(m.d.multiply(y0)), low, split)
    return m^


def _half_gcd[
    F: PolynomialField, //, keep_matrix: Bool = True
](mut x: Polynomial[F], mut y: Polynomial[F]) raises -> _Cofactors[F]:
    """Divide until deg(x) >= half > deg(y) for half = ceil(deg(x) / 2).

    Require deg(x) > deg(y). The pairs are those of Euclid's algorithm.
    Two calls on half the degree, one division and O(1) products take
    O(M(n) log n) time for n terms, with O(log n) recursion depth.
    """
    var m = _Cofactors[F]()
    var half = len(x) // 2
    if len(y) <= half:
        return m^
    # Matrices of polynomials pay off earlier within the recursion.
    if len(x) < max(4, F.gcd_cutoff() // 4):
        while len(y) > half:
            _divide_step[keep_matrix](x, y, m)
        return m^
    m = _reduce_top(x, y, half)
    if len(y) > half:
        _divide_step[keep_matrix](x, y, m)
        if len(y) > half:
            # The terms from here up have degree 2 (deg(x) - half).
            var next = _reduce_top(x, y, 2 * half - x.degree())
            comptime if keep_matrix:
                m.then(next^)
    return m^


def polynomial_gcd[
    F: PolynomialField
](left: Polynomial[F], right: Polynomial[F]) raises -> Polynomial[F]:
    """Return the monic gcd over an exact field, with gcd(0,0) = 0.

    For n >= m coefficients, use O(nm + n + 1) field operations by Euclid's
    algorithm. A prime field switches to recursive half-gcds from m = 6000
    on, for O(n/m M(m) + M(m) log m) time, where M(m) = O(m log m) is the
    time to multiply m terms. Owned storage is O(n+m+1). The inputs are
    unchanged.
    """
    var a = left.copy()
    var b = right.copy()
    if len(a) < len(b):
        swap(a, b)
    while len(b) != 0:
        _ = _reduce_polynomial[False](a, b)
        swap(a, b)
        if len(b) >= F.gcd_cutoff():
            _ = _half_gcd[False](a, b)
    if len(a) != 0:
        var inverse = F.divide(F.one(), a._coefficients[len(a) - 1])
        for i in range(len(a)):
            a._coefficients[i] = F.multiply(a._coefficients[i], inverse)
    return a^
