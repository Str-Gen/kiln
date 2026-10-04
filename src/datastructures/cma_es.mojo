"""Scalar positive-weight full-covariance CMA-ES; see docs/cma-es.md."""

from std.math import cos, exp, isfinite, log, sqrt
from std.sys import size_of
from .differential_evolution import ContinuousObjective, _DERandom


@fieldwise_init
struct CMAESResult(Copyable, Movable):
    """Owned best evaluated point, including the initial mean.

    evaluations counts successful calls; generations counts fully evaluated
    offspring populations, including a last one stopped by target/budget.
    termination is evaluation_budget, target_reached, or step_tolerance.
    Copy/storage O(D), move O(1). Fields are independent mutable snapshots.
    """

    var candidate: List[Float64]
    var score: Float64
    var evaluations: Int
    var generations: Int
    var termination: String


@fieldwise_init
struct _CMAFactors(Copyable, Movable):
    var basis: List[Float64]
    var axes: List[Float64]


def _cma_identity(n: Int) -> List[Float64]:
    var matrix = List[Float64](length=n * n, fill=0.0)
    for i in range(n):
        matrix[i * n + i] = 1.0
    return matrix^


def _cma_eigen(covariance: List[Float64], n: Int) raises -> _CMAFactors:
    # Scale before cyclic Jacobi rotations; fixed sweep cap bounds the work.
    var scale = Float64(0)
    for value in covariance:
        if not isfinite(value):
            raise Error("CMA-ES covariance is non-finite")
        scale = max(scale, abs(value))
    if scale <= 0:
        raise Error("CMA-ES covariance has collapsed")
    var matrix = covariance.copy()
    for i in range(n * n):
        matrix[i] /= scale
    var basis = _cma_identity(n)
    var converged = False
    for sweep in range(51):
        var off = Float64(0)
        for p in range(n):
            for q in range(p + 1, n):
                off = max(off, abs(matrix[p * n + q]))
        if off <= 1e-15:
            converged = True
            break
        if sweep == 50:
            break
        for p in range(n):
            for q in range(p + 1, n):
                var cross = matrix[p * n + q]
                if abs(cross) <= 1e-16:
                    continue
                var delta = (matrix[q * n + q] - matrix[p * n + p]) / 2
                var tangent = cross / (
                    abs(delta) + sqrt(delta * delta + cross * cross)
                )
                if delta < 0:
                    tangent = -tangent
                var cosine = 1 / sqrt(1 + tangent * tangent)
                var sine = tangent * cosine
                matrix[p * n + p] -= tangent * cross
                matrix[q * n + q] += tangent * cross
                matrix[p * n + q] = 0
                matrix[q * n + p] = 0
                for k in range(n):
                    if k != p and k != q:
                        var a = matrix[k * n + p]
                        var b = matrix[k * n + q]
                        matrix[k * n + p] = cosine * a - sine * b
                        matrix[p * n + k] = matrix[k * n + p]
                        matrix[k * n + q] = sine * a + cosine * b
                        matrix[q * n + k] = matrix[k * n + q]
                    var a = basis[k * n + p]
                    var b = basis[k * n + q]
                    basis[k * n + p] = cosine * a - sine * b
                    basis[k * n + q] = sine * a + cosine * b
    if not converged:
        raise Error("CMA-ES eigendecomposition did not converge")
    var axes = List[Float64](capacity=n)
    for i in range(n):
        var eigenvalue = matrix[i * n + i]
        if eigenvalue <= 1e-14:
            raise Error("CMA-ES covariance is singular or ill-conditioned")
        # Separate roots avoid underflow in eigenvalue * scale.
        axes.append(sqrt(eigenvalue) * sqrt(scale))
    return _CMAFactors(basis^, axes^)


struct _CMAState:
    var mean: List[Float64]
    var covariance: List[Float64]
    var path_sigma: List[Float64]
    var path_covariance: List[Float64]
    var weights: List[Float64]
    var sigma: Float64
    var effective: Float64
    var cs: Float64
    var cc: Float64
    var c1: Float64
    var cmu: Float64
    var damping: Float64
    var chi: Float64
    var updates: Int

    def __init__(
        out self, mean: List[Float64], sigma: Float64, population: Int
    ):
        var n = len(mean)
        var d = Float64(n)
        self.mean = mean.copy()
        self.sigma = sigma
        self.covariance = _cma_identity(n)
        self.path_sigma = List[Float64](length=n, fill=0.0)
        self.path_covariance = List[Float64](length=n, fill=0.0)
        self.weights = List[Float64]()
        var total = Float64(0)
        for i in range(population // 2):
            var weight = log(Float64(population // 2) + 0.5) - log(
                Float64(i + 1)
            )
            self.weights.append(weight)
            total += weight
        var squares = Float64(0)
        for i in range(len(self.weights)):
            self.weights[i] /= total
            squares += self.weights[i] * self.weights[i]
        self.effective = 1 / squares
        var mu = self.effective
        self.cs = (mu + 2) / (d + mu + 5)
        self.cc = (4 + mu / d) / (d + 4 + 2 * mu / d)
        self.c1 = 2 / ((d + 1.3) * (d + 1.3) + mu)
        self.cmu = min(
            1 - self.c1, 2 * (mu - 2 + 1 / mu) / ((d + 2) * (d + 2) + mu)
        )
        self.damping = (
            1 + 2 * max(Float64(0), sqrt((mu - 1) / (d + 1)) - 1) + self.cs
        )
        self.chi = sqrt(d) * (1 - 1 / (4 * d) + 1 / (21 * d * d))
        self.updates = 0

    def update(
        mut self,
        steps: List[List[Float64]],
        order: List[Int],
        basis: List[Float64],
        axes: List[Float64],
    ) raises:
        var n = len(self.mean)
        var weighted = List[Float64](length=n, fill=0.0)
        for rank in range(len(self.weights)):
            for j in range(n):
                weighted[j] += self.weights[rank] * steps[order[rank]][j]
        var whitened = List[Float64](length=n, fill=0.0)
        for k in range(n):
            var projection = Float64(0)
            for j in range(n):
                projection += basis[j * n + k] * weighted[j]
            projection /= axes[k]
            for j in range(n):
                whitened[j] += basis[j * n + k] * projection
        var norm = Float64(0)
        for j in range(n):
            self.path_sigma[j] = (1 - self.cs) * self.path_sigma[j] + sqrt(
                self.cs * (2 - self.cs) * self.effective
            ) * whitened[j]
            norm += self.path_sigma[j] * self.path_sigma[j]
            self.mean[j] += self.sigma * weighted[j]
            if not isfinite(self.mean[j]):
                raise Error("CMA-ES mean overflow")
        norm = sqrt(norm)
        self.updates += 1
        var correction = sqrt(
            1 - exp(2 * Float64(self.updates) * log(1 - self.cs))
        )
        var hsig = norm / correction < (1.4 + 2 / (Float64(n) + 1)) * self.chi
        for j in range(n):
            self.path_covariance[j] *= 1 - self.cc
            if hsig:
                self.path_covariance[j] += (
                    sqrt(self.cc * (2 - self.cc) * self.effective) * weighted[j]
                )
        var retain = 1 - self.c1 - self.cmu
        if not hsig:
            retain += self.c1 * self.cc * (2 - self.cc)
        for i in range(n):
            for j in range(i, n):
                var rank_mu = Float64(0)
                for rank in range(len(self.weights)):
                    rank_mu += (
                        self.weights[rank]
                        * steps[order[rank]][i]
                        * steps[order[rank]][j]
                    )
                var value = (
                    retain * self.covariance[i * n + j]
                    + self.c1
                    * self.path_covariance[i]
                    * self.path_covariance[j]
                    + self.cmu * rank_mu
                )
                if not isfinite(value) or (i == j and value <= 0):
                    raise Error("CMA-ES covariance overflow or collapse")
                self.covariance[i * n + j] = value
                self.covariance[j * n + i] = value
        self.sigma *= exp(self.cs / self.damping * (norm / self.chi - 1))
        if not isfinite(self.sigma) or self.sigma <= 0:
            raise Error("CMA-ES step size overflow or underflow")


def cma_es[
    Objective: ContinuousObjective
](
    mut objective: Objective,
    initial_mean: List[Float64],
    *,
    sigma: Float64,
    seed: UInt64,
    max_evaluations: Int,
    population_size: Optional[Int] = None,
    target_score: Optional[Float64] = None,
    step_tolerance: Optional[Float64] = None,
) raises -> CMAESResult:
    """Minimize an unconstrained Float64 objective with full covariance CMA-ES.

    Require a nonempty finite mean, finite sigma>0, budget>=1, optional
    population>=2 (default 4+floor(3*log(D))), finite target and finite positive
    step tolerance. Validate before calls; evaluate the initial mean first.
    Strict improvements retain the first best on ties. Target checks after
    every call precede budget checks. Partial populations consume the exact
    remaining budget without adaptation. Tolerance checks between populations
    use sigma*max(sqrt(C_ii)). No convergence/global-optimum guarantee.
    Objective errors/nonfinite scores and numerical breakdown raise. Borrowed
    inputs stay unchanged; only objective state mutates. No escaping views.
    O(D^2+P*D) storage; per generation O(D^3+P*D^2+P^2) worst-case internal
    work with capped Jacobi sweeps and stable insertion ranking. See contract
    for numerical limits, random protocol and termination details.
    """
    var n = len(initial_mean)
    if n == 0 or max_evaluations < 1:
        raise Error("require nonempty mean and positive evaluation budget")
    if not isfinite(sigma) or sigma <= 0:
        raise Error("sigma must be finite and positive")
    for value in initial_mean:
        if not isfinite(value):
            raise Error("initial mean must be finite")
    var population = 4 + Int(3 * log(Float64(n)))
    if population_size:
        population = population_size.value()
    if population < 2:
        raise Error("population must be at least two")
    if target_score and not isfinite(target_score.value()):
        raise Error("target must be finite")
    if step_tolerance:
        if not isfinite(step_tolerance.value()) or step_tolerance.value() <= 0:
            raise Error("step tolerance must be finite and positive")
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    if (
        n > MAX_INT // size_of[Float64]() // n
        or population > MAX_INT // size_of[Float64]() // n
        or population > MAX_INT // size_of[List[Float64]]()
    ):
        raise Error("CMA-ES storage size overflow")
    var best_score = objective.evaluate(initial_mean)
    if not isfinite(best_score):
        raise Error("objective must return finite scores")
    var result = CMAESResult(
        initial_mean.copy(), best_score, 1, 0, "evaluation_budget"
    )
    if target_score and best_score <= target_score.value():
        result.termination = "target_reached"
        return result^
    if max_evaluations == 1:
        return result^
    var state = _CMAState(initial_mean, sigma, population)
    var rng = _DERandom(seed)
    while result.evaluations < max_evaluations:
        if step_tolerance:
            var spread = Float64(0)
            for j in range(n):
                spread = max(spread, sqrt(state.covariance[j * n + j]))
            if state.sigma <= step_tolerance.value() / spread:
                result.termination = "step_tolerance"
                return result^
        var factors = _cma_eigen(state.covariance, n)
        var steps = List[List[Float64]]()
        var scores = List[Float64]()
        var order = List[Int]()
        for member in range(population):
            var normal = List[Float64](capacity=n)
            for _ in range(n):
                # Box-Muller: 1-unit is in (0,1]; fixed two draws per scalar.
                normal.append(
                    sqrt(-2 * log(1 - rng.unit()))
                    * cos(6.2831853071795864769 * rng.unit())
                )
            var step = List[Float64](length=n, fill=0.0)
            var point = state.mean.copy()
            for i in range(n):
                for j in range(n):
                    step[i] += (
                        factors.basis[i * n + j] * factors.axes[j] * normal[j]
                    )
                point[i] += state.sigma * step[i]
                if not isfinite(point[i]):
                    raise Error("CMA-ES sampled coordinate overflow")
            var score = objective.evaluate(point)
            if not isfinite(score):
                raise Error("objective must return finite scores")
            result.evaluations += 1
            if member == population - 1:
                result.generations += 1
            if score < result.score:
                result.candidate = point.copy()
                result.score = score
            if target_score and result.score <= target_score.value():
                result.termination = "target_reached"
                return result^
            if result.evaluations == max_evaluations:
                return result^
            steps.append(step^)
            scores.append(score)
            order.append(member)
            var index = member
            while index > 0 and scores[order[index]] < scores[order[index - 1]]:
                var previous = order[index - 1]
                order[index - 1] = order[index]
                order[index] = previous
                index -= 1
        state.update(steps, order, factors.basis, factors.axes)
    return result^
