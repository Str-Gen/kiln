"""Compile-time rational constants with exact reduction and checked results."""


def _gcd(a: Int128, b: Int128) -> Int128:
    # Copy each operand separately. With equal comptime parameters,
    # mutating both arguments in place can alias their constant storage.
    var x = -a if a < 0 else a
    var y = -b if b < 0 else b
    while y != 0:
        var r = x % y
        x = y
        y = r
    return x


@fieldwise_init
struct _Parts(ImplicitlyCopyable):
    var n: Int
    var d: Int


def _reduce[n: Int128, d: Int128]() -> _Parts:
    comptime assert d != 0, "static ratio denominator or divisor is zero"
    comptime g = _gcd(n, d)
    comptime assert g > 0, "missing static ratio divisor"
    comptime sign = -g if d < 0 else g
    comptime top = n // sign
    comptime bottom = d // sign
    comptime assert (
        Int128(Int.min) <= top <= Int128(Int.max)
    ), "static ratio numerator overflow"
    comptime assert bottom <= Int128(
        Int.max
    ), "static ratio denominator overflow"
    return _Parts(Int(top), Int(bottom))


comptime _Reduced[n: Int128, d: Int128] = _Ratio[
    _reduce[n, d]().n, _reduce[n, d]().d
]


# Public constructor. Reduce each term before exposing its value.
comptime StaticRatio[n: Int, d: Int = 1] = _Reduced[Int128(n), Int128(d)]


struct _Ratio[numerator: Int, denominator: Int](
    Comparable, ImplicitlyCopyable, Writable
):
    """Use StaticRatio[n,d] to construct a reduced fraction at compile time.

    Both terms fit Int and the denominator is positive. Zero has
    denominator one. All arithmetic and comparisons use constants.
    Only writing a value needs runtime work.
    """

    comptime _a = Int128(Self.numerator)
    comptime _b = Int128(Self.denominator)

    def __init__(out self):
        """Validate both reduced terms even for a discarded constant."""
        comptime assert (
            Self.denominator > 0
        ), "static ratio denominator must be positive"
        comptime assert (
            _gcd(Self._a, Self._b) == 1
        ), "static ratio must be reduced"

    @implicit
    def __init__[n: Int, d: Int](out self, other: _Ratio[n, d]):
        """Accept only an equivalent spelling of the same constant."""
        comptime assert (
            Self.numerator == n and Self.denominator == d
        ), "unequal static ratios"

    def __eq__(self, other: Self) -> Bool:
        """A single type denotes one exact constant."""
        return True

    def __lt__(self, other: Self) -> Bool:
        """A constant is never less than itself."""
        return False

    def write_to(self, mut writer: Some[Writer]):
        """Write a signed integer or a fraction using decimal digits."""
        writer.write(Self.numerator)
        comptime if Self.denominator != 1:
            writer.write("/", Self.denominator)

    # Each term has magnitude at most 2^63. A positive denominator
    # is strictly smaller. Even the sum of two cross-products fits
    # Int128, and its magnitude is also representable.
    comptime _Sum[n: Int, d: Int] = _Reduced[
        Self._a * Int128(d) + Self._b * Int128(n), Self._b * Int128(d)
    ]

    def __add__[n: Int, d: Int](self, other: _Ratio[n, d]) -> Self._Sum[n, d]:
        """Add two constants. Check representability after reduction."""
        return Self._Sum[n, d]()

    comptime _Difference[n: Int, d: Int] = _Reduced[
        Self._a * Int128(d) - Self._b * Int128(n), Self._b * Int128(d)
    ]

    def __sub__[
        n: Int, d: Int
    ](self, other: _Ratio[n, d]) -> Self._Difference[n, d]:
        """Subtract without first negating a narrow signed minimum."""
        return Self._Difference[n, d]()

    comptime _Product[n: Int, d: Int] = _Reduced[
        Self._a * Int128(n), Self._b * Int128(d)
    ]

    def __mul__[
        n: Int, d: Int
    ](self, other: _Ratio[n, d]) -> Self._Product[n, d]:
        """Multiply and reduce at compile time."""
        return Self._Product[n, d]()

    comptime _Quotient[n: Int, d: Int] = _Reduced[
        Self._a * Int128(d), Self._b * Int128(n)
    ]

    def __truediv__[
        n: Int, d: Int
    ](self, other: _Ratio[n, d]) -> Self._Quotient[n, d]:
        """Divide at compile time. Reject a zero divisor."""
        return Self._Quotient[n, d]()

    comptime _Common[n: Int, d: Int] = _Reduced[
        _gcd(Self._a, Int128(n)),
        (Self._b // _gcd(Self._b, Int128(d))) * Int128(d),
    ]

    def gcd[n: Int, d: Int](self, other: _Ratio[n, d]) -> Self._Common[n, d]:
        """Return the greatest common nonnegative tick. Two zeros give zero."""
        return Self._Common[n, d]()

    def __eq__[n: Int, d: Int](self, other: _Ratio[n, d]) -> Bool:
        """Compare reduced constants by exact cross products."""
        return Self._a * Int128(d) == Self._b * Int128(n)

    def __ne__[n: Int, d: Int](self, other: _Ratio[n, d]) -> Bool:
        """Compare reduced constants by exact cross products."""
        return Self._a * Int128(d) != Self._b * Int128(n)

    def __lt__[n: Int, d: Int](self, other: _Ratio[n, d]) -> Bool:
        """Compare reduced constants by exact cross products."""
        return Self._a * Int128(d) < Self._b * Int128(n)

    def __le__[n: Int, d: Int](self, other: _Ratio[n, d]) -> Bool:
        """Compare reduced constants by exact cross products."""
        return Self._a * Int128(d) <= Self._b * Int128(n)

    def __gt__[n: Int, d: Int](self, other: _Ratio[n, d]) -> Bool:
        """Compare reduced constants by exact cross products."""
        return Self._a * Int128(d) > Self._b * Int128(n)

    def __ge__[n: Int, d: Int](self, other: _Ratio[n, d]) -> Bool:
        """Compare reduced constants by exact cross products."""
        return Self._a * Int128(d) >= Self._b * Int128(n)
