"""Checked scalar numerical primitives. See docs/numerical-stability.md."""

from std.math import isfinite, inf, isnan, exp, log1p
from std.collections import ImmSpan
from ._compensated import _Compensated


enum NumericError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid numeric argument or unrepresentable result."""

    case nonfinite
    case overflow
    case zero_mass


struct CompensatedSum(Copyable, Movable):
    """Ordered Float64 summation. Independent copies. O(1) time and storage per operation.
    """

    var _sum: Float64
    var _correction: Float64

    def __init__(out self):
        """Begin at zero with no pending error."""
        self._sum = 0
        self._correction = 0

    def reset(mut self):
        """Forget all terms."""
        self = Self()

    def value(self) -> Float64:
        """Return the rounded total, zero when empty. Keep the correction."""
        return self._sum + self._correction

    def add(mut self, x: Float64) raises NumericError:
        """Append one finite term. Reject overflow without modifying state."""
        if not isfinite(x):
            raise NumericError.nonfinite
        var next = _Compensated()
        next._sum = self._sum
        next._error = self._correction
        next.add(x)
        if not isfinite(next.value()):
            raise NumericError.overflow
        self._sum = next._sum
        self._correction = next._error

    def merge(mut self, other: Self) raises NumericError:
        """Append other's main term then correction. Reject overflow atomically.

        Preserve other. Rounding depends on partition and merge order.
        """
        var next = self.copy()
        next.add(other._sum)
        next.add(other._correction)
        self = next^


def _peak(x: ImmSpan[Float64, _]) raises NumericError -> Tuple[Float64, Int]:
    var peak = -inf[.float64]()
    var pivot = 0
    for i in range(len(x)):
        if isnan(x[i]):
            raise NumericError.nonfinite
        if x[i] > peak:
            peak = x[i]
            pivot = i
    return peak, pivot


def log_sum_exp(x: ImmSpan[Float64, _]) raises NumericError -> Float64:
    """Return log(sum(exp(x))) in O(n) time and constant space.

    Empty and all -inf give -inf. Any NaN raises, otherwise +inf wins.
    Retain a small tail by separating one maximum before log1p.
    """
    var (peak, pivot) = _peak(x)
    if not isfinite(peak):
        return peak
    var rest = _Compensated()
    for i in range(len(x)):
        if i != pivot:
            rest.add(exp(x[i] - peak))
    return peak + log1p(rest.value())


def softmax(x: ImmSpan[Float64, _]) raises NumericError -> List[Float64]:
    """Own normalized exponential weights in input order. O(n) time and output.

    Reject NaN, empty input and all -inf. Split mass equally among +inf
    entries if present. Finite tails may underflow to zero. No input mutation.
    """
    var (peak, _) = _peak(x)
    if peak == -inf[.float64]():
        raise NumericError.zero_mass
    var weights = List[Float64](capacity=len(x))
    var s = _Compensated()
    for v in x:
        var w = exp(v - peak) if isfinite(peak) else Float64(Int(v == peak))
        weights.append(w)
        s.add(w)
    var total = s.value()
    for i in range(len(x)):
        weights[i] /= total
    return weights^
