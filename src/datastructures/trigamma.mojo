"""Checked trigamma over scalar inputs and independent groups."""

from std.collections import ImmSpan
from ._special import SpecialFunctionError
from ._psi import _psi, _psi_many
from .series_sum import SeriesAccumulator, CompensatedSeries


def trigamma[
    P: SeriesAccumulator = CompensatedSeries
](x: Float64) raises SpecialFunctionError -> Float64:
    """Return the second derivative of log|Gamma(x)|.

    Require finite x outside the nonpositive integers. Reject overflow.
    The recurrence uses P for positive-term accumulation. Constant
    work and space for fixed order and constant-time P.
    """
    return _psi[1, P, 1](x, 0)


def trigamma_many[
    width: Int = 1, P: SeriesAccumulator = CompensatedSeries
](xs: ImmSpan[Float64, _]) raises SpecialFunctionError -> List[Float64]:
    """Apply trigamma to borrowed values in order without mutation.

    Width is 1, 2, 4 or 8. Report the first failing index. Empty
    gives an empty List. O(1+n) time and owned output, O(width)
    scratch for fixed order and constant-time P.
    """
    return _psi_many[1, width, P](xs)
