"""Scalar unconstrained L-BFGS; see docs/lbfgs.md for numerical contracts."""

from std.math import isfinite


trait DifferentiableObjective:
    """Supply a deterministic smooth value and gradient at borrowed x.

    Return exactly len(x) gradient entries. State may be mutated for counters;
    exceptions propagate. Non-finite trial values are rejected by line search.
    """

    def evaluate(
        mut self, x: List[Float64]
    ) raises -> Tuple[Float64, List[Float64]]:
        ...


@fieldwise_init
struct LBFGSResult(Copyable, Movable):
    """Owned last accepted iterate (initial evaluation if none accepted).

    Copy/storage O(n), move O(1). Fields are independent mutable snapshots.
    evaluations includes rejected/non-finite calls; iterations counts accepted
    steps. Only termination == "converged" means gradient tolerance was met.
    """

    var candidate: List[Float64]
    var score: Float64
    var gradient: List[Float64]
    var evaluations: Int
    var iterations: Int
    var termination: String


def _lbfgs_finite(x: List[Float64]) -> Bool:
    for value in x:
        if not isfinite(value):
            return False
    return True


def _lbfgs_dot(a: List[Float64], b: List[Float64]) -> Float64:
    var total = Float64(0)
    for i in range(len(a)):
        total += a[i] * b[i]
    return total


def _lbfgs_norm(x: List[Float64]) -> Float64:
    var norm = Float64(0)
    for value in x:
        norm = max(norm, abs(value))
    return norm


@fieldwise_init
struct _LBFGSPair(Copyable, Movable):
    var s: List[Float64]
    var y: List[Float64]
    var rho: Float64
    var scale: Float64


def _lbfgs_direction(
    g: List[Float64], history: List[_LBFGSPair]
) -> List[Float64]:
    var q = g.copy()
    var alpha = List[Float64](length=len(history), fill=0)
    for j in range(len(history) - 1, -1, -1):
        alpha[j] = history[j].rho * _lbfgs_dot(history[j].s, q)
        for i in range(len(q)):
            q[i] -= alpha[j] * history[j].y[i]
    var scale = Float64(1)
    if len(history):
        scale = history[len(history) - 1].scale
    for i in range(len(q)):
        q[i] *= scale
    for j in range(len(history)):
        var beta = history[j].rho * _lbfgs_dot(history[j].y, q)
        for i in range(len(q)):
            q[i] += history[j].s[i] * (alpha[j] - beta)
    for i in range(len(q)):
        q[i] = -q[i]
    return q^


def lbfgs[
    Objective: DifferentiableObjective
](
    mut objective: Objective,
    initial: List[Float64],
    *,
    history_size: Int = 10,
    max_iterations: Int = 200,
    max_evaluations: Int = 2000,
    max_line_search: Int = 40,
    gradient_tolerance: Float64 = 1e-6,
    c1: Float64 = 1e-4,
    c2: Float64 = 0.9,
    max_step: Float64 = 1e20,
) raises -> LBFGSResult:
    """Minimize a smooth Float64 objective without bounds or global guarantees.

    Require nonempty finite initial, history_size>0, max_iterations>=0,
    max_evaluations>=1, max_line_search>0, finite tolerance>=0,
    0<c1<c2<1, and finite max_step>0. Invalid arguments raise before callbacks;
    malformed gradient lengths raise and callback errors propagate.
    Inputs stay unchanged; only objective state mutates. Empty input raises.
    Strong-Wolfe accepted steps alone update the owned result. Numerical
    failures return statuses documented in docs/lbfgs.md. Initial evaluation
    always occurs and may itself be non-finite. O(m*n) auxiliary storage;
    O((m+L)*n + callback costs) per iteration, with L bounded by line budget.
    """
    if not len(initial) or not _lbfgs_finite(initial):
        raise Error("initial vector must be nonempty and finite")
    if (
        history_size <= 0
        or max_iterations < 0
        or max_evaluations < 1
        or max_line_search < 1
    ):
        raise Error("invalid L-BFGS history or budget")
    if not isfinite(gradient_tolerance) or gradient_tolerance < 0:
        raise Error("gradient tolerance must be finite and nonnegative")
    if not isfinite(c1) or not isfinite(c2) or (c1 <= 0 or c1 >= c2 or c2 >= 1):
        raise Error("require finite 0 < c1 < c2 < 1")
    if not isfinite(max_step) or max_step <= 0:
        raise Error("max_step must be finite and positive")
    var first = objective.evaluate(initial)
    if len(first[1]) != len(initial):
        raise Error("gradient dimension mismatch")
    var result = LBFGSResult(
        initial.copy(), first[0], first[1].copy(), 1, 0, "iteration_budget"
    )
    if not isfinite(result.score) or not _lbfgs_finite(result.gradient):
        result.termination = "non_finite_initial"
        return result^
    var history = List[_LBFGSPair]()
    while True:
        if _lbfgs_norm(result.gradient) <= gradient_tolerance:
            result.termination = "converged"
            return result^
        if result.iterations == max_iterations:
            result.termination = "iteration_budget"
            return result^
        if result.evaluations == max_evaluations:
            result.termination = "evaluation_budget"
            return result^
        var direction = _lbfgs_direction(result.gradient, history)
        var slope = _lbfgs_dot(result.gradient, direction)
        if not _lbfgs_finite(direction) or not isfinite(slope) or slope >= 0:
            history.clear()
            for i in range(len(direction)):
                direction[i] = -result.gradient[i]
            slope = _lbfgs_dot(result.gradient, direction)
        if not isfinite(slope) or slope >= 0:
            result.termination = "numerical_error"
            return result^
        var step = min(Float64(1), max_step)
        var low = Float64(0)
        var high = Float64(0)
        var bracketed = False
        var low_score = result.score
        var accepted = False
        for _ in range(max_line_search):
            if result.evaluations == max_evaluations:
                result.termination = "evaluation_budget"
                return result^
            var trial = result.candidate.copy()
            var changed = False
            for i in range(len(trial)):
                trial[i] += step * direction[i]
                changed = changed or trial[i] != result.candidate[i]
            if not changed:
                result.termination = "stalled"
                return result^
            var valid = _lbfgs_finite(trial)
            var value = Float64(0)
            var gradient = List[Float64]()
            if valid:
                var evaluation = objective.evaluate(trial)
                result.evaluations += 1
                value = evaluation[0]
                gradient = evaluation[1].copy()
                if len(gradient) != len(trial):
                    raise Error("gradient dimension mismatch")
                valid = isfinite(value) and _lbfgs_finite(gradient)
            var trial_slope = Float64(0)
            if valid:
                trial_slope = _lbfgs_dot(gradient, direction)
                valid = isfinite(trial_slope)
            if (
                not valid
                or value > result.score + c1 * step * slope
                or (low > 0 and value >= low_score)
            ):
                high = step
                bracketed = True
            elif abs(trial_slope) <= c2 * abs(slope):
                var s = trial.copy()
                var y = gradient.copy()
                for i in range(len(s)):
                    s[i] -= result.candidate[i]
                    y[i] -= result.gradient[i]
                var sy = _lbfgs_dot(s, y)
                var yy = _lbfgs_dot(y, y)
                # Skip unsafe curvature; retain positive definite H.
                if isfinite(sy) and isfinite(yy) and sy > 0 and yy > 0:
                    var rho = 1 / sy
                    var scale = sy / yy
                    if isfinite(rho) and isfinite(scale) and scale > 0:
                        if len(history) == history_size:
                            _ = history.pop(0)
                        history.append(_LBFGSPair(s^, y^, rho, scale))
                result.candidate = trial^
                result.score = value
                result.gradient = gradient^
                result.iterations += 1
                accepted = True
                break
            elif trial_slope >= 0:
                high = step
                bracketed = True
            else:
                low = step
                low_score = value
            var next_step = min(step * 2, max_step)
            if bracketed:
                next_step = low + (high - low) * 0.5
            if next_step == step or next_step <= 0:
                result.termination = "line_search_failed"
                return result^
            step = next_step
        if not accepted:
            result.termination = "line_search_failed"
            return result^
