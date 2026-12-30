"""Exact partial masses and directed binary64 cuts for discrete selection."""
from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.math import nextafter
from std.memory import bitcast
from ._big_division import _left_words
from ._exact_products import _Factor
from .big_integer import BigInt
from .big_rational import _round_bits, _RatioRounding


def _unit_of(f: _Factor) -> Int:
    return f.shift + Int(count_trailing_zeros(f.mantissa))


def _weight_unit(weights: ImmSpan[Float64, _]) -> Int:
    # Largest common power of two, measured in subnormal units. Require
    # finite nonnegative inputs and at least one positive element.
    var unit = Int.max
    for x in weights:
        if x > 0:
            unit = min(unit, _unit_of(_Factor(x)))
    return unit


def _integer_weight(x: Float64, unit: Int) -> BigInt:
    if x == 0:
        return BigInt()
    var f = _Factor(x)
    if f.shift <= unit:
        return BigInt.from_unsigned(f.mantissa >> UInt64(unit - f.shift))
    var value = BigInt.from_unsigned(f.mantissa)
    value._words = _left_words(value._words, f.shift - unit)
    return value^


def _small_total(weights: ImmSpan[Float64, _], unit: Int) -> UInt64:
    # Every partial integer sum must be exactly representable. Zero
    # indicates a wide sum. A left shift requires a normal mantissa.
    var total = UInt64(0)
    for x in weights:
        if x == 0:
            continue
        var f = _Factor(x)
        if f.shift > unit:
            return 0
        total += f.mantissa >> UInt64(unit - f.shift)
        if total > UInt64(1) << 53:
            return 0
    return total


enum _WeightBoundary(Equatable, ImplicitlyCopyable):
    case sampling
    case lower
    case upper


def _directed[rule: _WeightBoundary](a: BigInt, b: BigInt) -> Float64:
    # The caller provides 0 <= a <= b and b > 0.
    if not a:
        return 0
    var shift = min(1074, 53 + b.bit_length() - a.bit_length())
    comptime direction = _RatioRounding.downward if rule == _WeightBoundary.lower else _RatioRounding.upward
    return bitcast[.float64](
        _round_bits[direction](_left_words(a._words, shift), b._words, shift)
    )


struct _CumulativeWeights(Movable):
    """Advance over previously validated weights in their original order."""

    var _unit: Int
    var _small: UInt64
    var _sum: UInt64
    var _total: BigInt
    var _prefix: BigInt

    def __init__(out self, weights: ImmSpan[Float64, _]):
        self._unit = _weight_unit(weights)
        self._small = _small_total(weights, self._unit)
        self._sum = 0
        self._total = BigInt()
        self._prefix = BigInt()
        if not self._small:
            for x in weights:
                if x:
                    self._total = self._total + _integer_weight(x, self._unit)

    def __init__(out self, *, var scaled_total: BigInt, unit: Int):
        # A supplied total may include evicted observations. Their mass
        # contributes to the denominator even though the prefix stops early.
        self._unit = unit
        self._small = (
            scaled_total._unsigned() if scaled_total.bit_length() <= 53 else 0
        )
        self._total = scaled_total^
        self._sum = 0
        self._prefix = BigInt()

    def advance[
        rule: _WeightBoundary = .sampling
    ](mut self, weight: Float64) -> Float64:
        # Positive weights only. Sampling uses a strict comparison
        # against a ceiling. Lower tails need a floor for p <= prefix.
        # Upper tails need a ceiling for p >= 1 - prefix.
        if self._small:
            var f = _Factor(weight)
            self._sum += f.mantissa >> UInt64(self._unit - f.shift)
            var a = Float64(self._sum)
            var b = Float64(self._small)
            comptime if rule == _WeightBoundary.upper:
                a = b - a
            var x = a / b
            # The exact nonzero residual has magnitude >= 2^-105.
            var residual = (-x).fma(b, a)
            comptime if rule == _WeightBoundary.lower:
                return nextafter(x, 0) if residual < 0 else x
            else:
                return nextafter(x, 1) if residual > 0 else x
        self._prefix = self._prefix + _integer_weight(weight, self._unit)
        comptime if rule == _WeightBoundary.upper:
            return _directed[rule](self._total - self._prefix, self._total)
        else:
            return _directed[rule](self._prefix, self._total)
