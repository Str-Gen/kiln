"""Exact partial masses and directed binary64 cuts for discrete selection."""
from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.math import nextafter
from std.memory import bitcast
from ._big_division import _left_words
from ._exact_products import _Factor
from .big_integer import BigInt
from .big_rational import _round_bits


def _weight_unit(weights: ImmSpan[Float64, _]) -> Int:
    # Largest common power of two, measured in subnormal units. Require
    # finite nonnegative inputs and at least one positive element.
    var unit = Int.max
    for x in weights:
        if x > 0:
            var f = _Factor(x)
            unit = min(unit, f.shift + Int(count_trailing_zeros(f.mantissa)))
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

    def advance(mut self, weight: Float64) -> Float64:
        # Positive weights only. Return the least binary64 value >=
        # prefix / total. This preserves even strict comparisons at ties.
        if self._small:
            var f = _Factor(weight)
            self._sum += f.mantissa >> UInt64(self._unit - f.shift)
            var a = Float64(self._sum)
            var b = Float64(self._small)
            var x = a / b
            # The exact nonzero residual has magnitude >= 2^-105.
            return nextafter(x, 1) if (-x).fma(b, a) > 0 else x
        self._prefix = self._prefix + _integer_weight(weight, self._unit)
        var shift = min(
            1074, 53 + self._total.bit_length() - self._prefix.bit_length()
        )
        return bitcast[.float64](
            _round_bits[True](
                _left_words(self._prefix._words, shift),
                self._total._words,
                shift,
            )
        )
