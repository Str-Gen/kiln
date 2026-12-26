"""Two-term expansions for rare decisions near a floating-point boundary."""

from std.math import frexp
from ._compensated import _compensated_add


struct _FloatPair(ImplicitlyCopyable):
    """Finite hi+lo with a small residual. Keep intermediates in range."""

    var hi: Float64
    var lo: Float64

    def __init__(out self, hi: Float64, lo: Float64 = 0):
        self.hi = hi
        self.lo = lo

    @staticmethod
    def _normalize(a: Float64, b: Float64) -> Self:
        var (hi, lo) = _compensated_add[1](a, 0, b)
        return Self(hi, lo)

    def __add__(self, other: Self) -> Self:
        var (s, r) = _compensated_add[1](self.hi, 0, other.hi)
        return Self._normalize(s, r + (self.lo + other.lo))

    def __sub__(self, other: Self) -> Self:
        return self + Self(-other.hi, -other.lo)

    def __mul__(self, other: Self) -> Self:
        var p = self.hi * other.hi
        var e = self.hi.fma(other.hi, -p)
        return Self._normalize(p, e + (self.hi * other.lo + self.lo * other.hi))

    def __truediv__(self, other: Self) -> Self:
        var q = self.hi / other.hi
        var r = (-q).fma(other.hi, self.hi) + (-q).fma(other.lo, self.lo)
        return Self._normalize(q, r / other.hi)

    @staticmethod
    def ln_two() -> Self:
        return Self(0.69314718055994530942, 2.31904681384629961549e-17)

    def log(self) -> Self:
        # Positive argument. Reduce hi to [sqrt(1/2),sqrt(2)) then
        # use log(z) = 2 atanh((z-1)/(z+1)), with |t| < 0.172.
        var parts = frexp(self.hi)
        var v = parts[0]
        var e = Int(parts[1])
        if v < 0.70710678118654752440:
            v *= 2
            e -= 1
        var t = (Self(v) - Self(1)) / (Self(v) + Self(1))
        var square = t * t
        var poly = Self(0)
        for k in range(18, -1, -1):
            poly = poly * square + Self(1) / Self(Float64(2 * k + 1))
        var main = Self(Float64(e)) * Self.ln_two() + Self(2) * t * poly
        return main + Self(self.lo / self.hi)
