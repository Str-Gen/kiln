"""Local relative conditioning using supplied, estimated or jet derivatives."""

from std.collections import ImmSpan
from std.math import inf, isfinite, nan
from ._binary_scale import _mul_div_magnitude
from ._differentiation import DifferentiationError
from ._probability import _load_tail
from .adaptive_difference import (
    AdaptiveDifference,
    DifferenceError,
    _options,
    adaptive_difference,
)
from .taylor_jet import JetFunction, TaylorJet


def _relative(x: Float64, y: Float64, slope: Float64) -> Float64:
    if y == 0:
        if x == 0 or slope == 0:
            return nan[.float64]()
        return inf[.float64]()
    return _mul_div_magnitude(x, slope, y)


def relative_condition_number(
    x: Float64, value: Float64, derivative: Float64
) raises DifferenceError -> Float64:
    """Round |x * derivative / value| once for finite arguments in O(1).

    A zero value gives NaN if either factor is zero, +inf otherwise.
    Overflow yields +inf. Reject nonfinite arguments.
    """
    if not isfinite(x) or not isfinite(value) or not isfinite(derivative):
        raise DifferenceError.nonfinite_input
    return _relative(x, value, derivative)


@fieldwise_init
struct EvaluationCondition(ImplicitlyCopyable):
    """Condition estimate, f(x), derivative details and total callback count."""

    var value: Float64
    var function_value: Float64
    var derivative: AdaptiveDifference
    var evaluations: Int


def evaluation_condition_number[
    order: Int = 6, side: Int = 0
](
    f: Some[def(Float64) -> Float64],
    x: Float64,
    *,
    step: Float64 = 0,
    abs_tol: Float64 = 1e-10,
    rel_tol: Float64 = 1e-10,
    max_evaluations: Int = 129,
) raises DifferenceError -> EvaluationCondition:
    """Estimate |x f'(x) / f(x)| with one center call plus adaptive_difference.

    Require finite x and at least order+3 calls. Step, tolerances, grid,
    stop status and derivative errors follow adaptive_difference. Apply
    relative_condition_number rules to finite results. A callback is
    borrowed. Do not roll back its effects. O(k) work plus k calls and
    O(order) scratch, where k never exceeds max_evaluations.
    """
    if max_evaluations < order + 3:
        raise DifferenceError.invalid_budget
    var budget = max_evaluations - 1
    _options[order, side](step, abs_tol, rel_tol, budget)
    if not isfinite(x):
        raise DifferenceError.nonfinite_input
    var y = f(x)
    if not isfinite(y):
        raise DifferenceError.nonfinite_sample
    var d = adaptive_difference[order, side](
        f,
        x,
        step=step,
        abs_tol=abs_tol,
        rel_tol=rel_tol,
        max_evaluations=budget,
    )
    return EvaluationCondition(
        _relative(x, y, d.value), y, d, 1 + d.evaluations
    )


def jet_condition_numbers[
    F: JetFunction, width: Int = 1
](points: ImmSpan[Float64, _]) raises DifferentiationError -> List[Float64]:
    """Get first-order condition numbers in one jet pass over borrowed points.

    F operates on independent lanes. Evaluate groups of 1, 2, 4 or 8
    and repeat a live point to pad the tail. Propagate jet errors. Return
    an owned list with the same zero and overflow rules as the scalar
    operation. Empty input makes no calls. O(1+n) time and result space
    plus ceil(n/width) calls, O(1) scratch apart from F.
    """
    var out = List[Float64](length=len(points), fill=0)
    for i in range(0, len(points), width):
        var x = _load_tail[width](points, i)
        var jet = F.evaluate(TaylorJet[1, width].variable(x))
        var y = jet.value()
        var slope = jet.derivative(1)
        for j in range(min(width, len(points) - i)):
            out[i + j] = _relative(x[j], y[j], slope[j])
    return out^
