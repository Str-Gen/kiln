"""Scalar dense GP and bounded Bayesian minimization; see docs/bayesian-optimization.md."""
from std.collections import ImmSpan, Span
from std.math import exp, erfc, isfinite, max, sqrt
from std.sys import size_of
from ._optimization_random import _OptimizationRandom
from .differential_evolution import ContinuousObjective, differential_evolution


def _gp_parameters(
    length: Float64,
    signal: Float64,
    noise: Float64,
    jitter: Float64,
    mean: Float64,
) raises:
    if (
        not isfinite(length)
        or length <= 0
        or not isfinite(signal)
        or signal <= 0
    ):
        raise Error(
            "length scale and signal variance must be finite and positive"
        )
    if (
        not isfinite(noise)
        or noise < 0
        or not isfinite(jitter)
        or jitter < 0
        or not isfinite(mean)
    ):
        raise Error(
            "noise/jitter must be finite and nonnegative; mean must be finite"
        )
    if not isfinite(signal + noise + jitter):
        raise Error("covariance diagonal overflows")


@fieldwise_init
struct GPPrediction(Copyable, Movable):
    """Latent mean and variance (excludes observation noise/jitter); O(1) snapshot.
    """

    var mean: Float64
    var variance: Float64


struct GaussianProcess(Copyable, Movable):
    """Owning fixed isotropic squared-exponential GP with constant prior mean.

    Construction fits a snapshot using Cholesky, O(1+n^3+n^2*D) time and
    O(1+n^2+n*D) space. Copy has the same space cost; move O(1). No exposed views.
    See constructor and predict for validation and numerical failure behavior.
    """

    var _points: List[List[Float64]]
    var _factor: List[Float64]
    var _alpha: List[Float64]
    var _dimension: Int
    var _length: Float64
    var _signal: Float64
    var _mean: Float64

    def __init__(
        out self,
        points: List[List[Float64]],
        values: List[Float64],
        *,
        dimension: Int,
        length_scale: Float64 = 0.2,
        signal_variance: Float64 = 1.0,
        noise_variance: Float64 = 0.0,
        jitter: Float64 = 1e-10,
        prior_mean: Float64 = 0.0,
    ) raises:
        """Fit borrowed finite n-by-D points and n values, D>0; empty is a prior.

        Positive finite length/signal; nonnegative finite noise/jitter. Duplicate
        points allowed if the regularized covariance factors. Raise on invalid
        shapes, nonpositive pivots or nonfinite arithmetic; no adaptive jitter.
        All inputs are copied; no mutation or reference invalidation.
        """
        _gp_parameters(
            length_scale, signal_variance, noise_variance, jitter, prior_mean
        )
        var n = len(points)
        if dimension <= 0 or len(values) != n:
            raise Error("invalid GP dimensions")
        comptime LIMIT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
        if n > 0 and (
            n > LIMIT // size_of[Float64]() // n
            or dimension > LIMIT // size_of[Float64]() // n
        ):
            raise Error("GP storage size overflows Int")
        for i in range(n):
            if len(points[i]) != dimension or not isfinite(values[i]):
                raise Error("invalid GP observation")
            for coordinate in points[i]:
                if not isfinite(coordinate):
                    raise Error("GP coordinates must be finite")
        self._points = points.copy()
        self._dimension = dimension
        self._length = length_scale
        self._signal = signal_variance
        self._mean = prior_mean
        self._factor = List[Float64](fill=0.0, length=n * n)
        self._alpha = List[Float64](fill=0.0, length=n)
        for i in range(n):
            for j in range(i + 1):
                var value = self._kernel(Span(points[i]), Span(points[j]))
                if i == j:
                    value += noise_variance + jitter
                for k in range(j):
                    value -= self._factor[i * n + k] * self._factor[j * n + k]
                if not isfinite(value) or (i == j and value <= 0):
                    raise Error(
                        "GP covariance is numerically non-positive-definite"
                    )
                self._factor[i * n + j] = (
                    sqrt(value) if i == j else value / self._factor[j * n + j]
                )
            var residual = values[i] - prior_mean
            for j in range(i):
                residual -= self._factor[i * n + j] * self._alpha[j]
            self._alpha[i] = residual / self._factor[i * n + i]
        for i in range(n - 1, -1, -1):
            var residual = self._alpha[i]
            for j in range(i + 1, n):
                residual -= self._factor[j * n + i] * self._alpha[j]
            self._alpha[i] = residual / self._factor[i * n + i]
            if not isfinite(self._alpha[i]):
                raise Error("GP solve overflow; rescale observations")

    def _kernel(
        self, a: ImmSpan[Float64, _], b: ImmSpan[Float64, _]
    ) -> Float64:
        var squared = Float64(0)
        for j in range(self._dimension):
            var difference = a[j] - b[j]
            var delta = difference / self._length
            if not isfinite(difference):
                delta = a[j] / self._length - b[j] / self._length
            squared += delta * delta
        return self._signal * exp(-0.5 * squared)

    def predict(self, point: List[Float64]) raises -> GPPrediction:
        """Predict at a borrowed list of coordinates."""
        return self.predict(Span(point))

    def predict(self, point: ImmSpan[Float64, _]) raises -> GPPrediction:
        """Predict at finite D-vector; O(n^2+nD+D) time, O(n+1) scratch.

        Empty training data returns the prior. No mutation; owned O(1) result.
        Raise on invalid point/nonfinite arithmetic/materially negative variance;
        clamp roundoff within 1e-10*max(1,n)*signal variance to zero.
        """
        if len(point) != self._dimension:
            raise Error("prediction dimension mismatch")
        for coordinate in point:
            if not isfinite(coordinate):
                raise Error("prediction coordinates must be finite")
        var n = len(self._points)
        var solved = List[Float64](fill=0.0, length=n)
        var mean = self._mean
        var reduction = Float64(0)
        for i in range(n):
            var covariance = self._kernel(point, Span(self._points[i]))
            mean += covariance * self._alpha[i]
            for j in range(i):
                covariance -= self._factor[i * n + j] * solved[j]
            solved[i] = covariance / self._factor[i * n + i]
            reduction += solved[i] * solved[i]
        var variance = self._signal - reduction
        if (
            not isfinite(mean)
            or not isfinite(variance)
            or variance < -(1e-10 * Float64(max(1, n))) * self._signal
        ):
            raise Error("GP prediction numerical failure; rescale data")
        return GPPrediction(mean, max(Float64(0), variance))


def expected_improvement(
    mean: Float64,
    variance: Float64,
    best_score: Float64,
    *,
    exploration: Float64 = 0.0,
) raises -> Float64:
    """Minimization EI: E[max(best-exploration-Y,0)], Y~N(mean,variance).

    O(1), no mutation. Require finite arguments, variance/exploration>=0.
    Zero variance returns deterministic improvement. Raise on arithmetic overflow;
    far negative tails may underflow to zero. This is ordinary, not noisy EI.
    """
    if (
        not isfinite(mean)
        or not isfinite(variance)
        or variance < 0
        or not isfinite(best_score)
        or not isfinite(exploration)
        or exploration < 0
    ):
        raise Error("invalid expected improvement arguments")
    var improvement = best_score - mean - exploration
    if not isfinite(improvement):
        raise Error("expected improvement overflow")
    if variance == 0:
        return max(Float64(0), improvement)
    var sigma = sqrt(variance)
    var z = improvement / sigma
    # Handle division overflow before forming infinity times zero.
    if not isfinite(z):
        return max(Float64(0), improvement)
    var value = improvement * (
        0.5 * erfc(-z * 0.7071067811865475244)
    ) + sigma * 0.39894228040143267794 * exp(-0.5 * z * z)
    if not isfinite(value):
        raise Error("expected improvement overflow")
    return max(Float64(0), value)


@fieldwise_init
struct _EIAcquisition(ContinuousObjective):
    var model: GaussianProcess
    var best: Float64
    var exploration: Float64

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        var prediction = self.model.predict(x)
        return -expected_improvement(
            prediction.mean,
            prediction.variance,
            self.best,
            exploration=self.exploration,
        )


@fieldwise_init
struct BayesianOptimizationResult(Copyable, Movable):
    """Owned first-best evaluated point, score and actual expensive call count.

    termination is evaluation_budget or target_reached; acquisition calls are
    excluded. O(D) storage/copy, O(1) move. Fields are independent snapshots.
    """

    var candidate: List[Float64]
    var score: Float64
    var evaluations: Int
    var termination: String


def bayesian_optimization[
    Objective: ContinuousObjective
](
    mut objective: Objective,
    lower_bounds: List[Float64],
    upper_bounds: List[Float64],
    *,
    seed: UInt64,
    max_evaluations: Int,
    initial_samples: Int = 5,
    acquisition_evaluations: Int = 400,
    acquisition_population: Int = 20,
    length_scale: Float64 = 0.2,
    signal_variance: Float64 = 1.0,
    prior_mean: Float64 = 0.0,
    jitter: Float64 = 1e-10,
    exploration: Float64 = 0.0,
    target_score: Optional[Float64] = None,
) raises -> BayesianOptimizationResult:
    """Minimize a deterministic expensive objective using fixed GP/EI and DE.

    Borrow finite ordered D>0 bounds with finite widths; fixed coordinates allowed.
    Require 1<=initial_samples<=budget, acquisition budget>=population>=4, valid
    GP parameters, nonnegative finite exploration and finite optional target.
    Validate configuration before calling objective. All expensive calls count;
    check target after each, prefer target over budget. Ties preserve first best.
    Seeded uniform initialization, then GP refits and DE on normalized coordinates.
    No output scaling, deduplication or global-optimum guarantee. Numerical and
    objective errors propagate; earlier objective side effects are not rolled back.
    Inputs unchanged except objective; owned result, no escaping views. For B calls,
    A acquisition evaluations, P population, O(B^4+DB^3+A(B^3+DB^2+BD)) expected
    overhead plus objective costs; O(B^2+BD+PD) space. See full contract for bounds.
    """
    var dimension = len(lower_bounds)
    if dimension == 0 or len(upper_bounds) != dimension:
        raise Error("bounds must have matching nonzero dimensions")
    if (
        initial_samples < 1
        or max_evaluations < initial_samples
        or acquisition_population < 4
        or acquisition_evaluations < acquisition_population
    ):
        raise Error("invalid Bayesian optimization budgets")
    _gp_parameters(length_scale, signal_variance, 0.0, jitter, prior_mean)
    if (
        not isfinite(exploration)
        or exploration < 0
        or (target_score and not isfinite(target_score.value()))
    ):
        raise Error("invalid exploration or target")
    comptime LIMIT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    if (
        max_evaluations > LIMIT // size_of[Float64]() // max_evaluations
        or dimension > LIMIT // size_of[Float64]() // max_evaluations
        or dimension > LIMIT // size_of[Float64]() // acquisition_population
        or acquisition_population > LIMIT // size_of[List[Float64]]()
    ):
        raise Error("optimizer storage size overflows Int")
    var unit_lower = List[Float64](fill=0.0, length=dimension)
    var unit_upper = List[Float64](fill=1.0, length=dimension)
    for j in range(dimension):
        if (
            not isfinite(lower_bounds[j])
            or not isfinite(upper_bounds[j])
            or lower_bounds[j] > upper_bounds[j]
            or not isfinite(upper_bounds[j] - lower_bounds[j])
        ):
            raise Error("bounds must be finite, ordered and have finite widths")
        if lower_bounds[j] == upper_bounds[j]:
            unit_upper[j] = 0.0
    var rng = _OptimizationRandom(seed)
    var points = List[List[Float64]]()
    var scores = List[Float64]()
    var best = List[Float64]()
    var best_score = Float64(0)
    for iteration in range(max_evaluations):
        var unit_point = List[Float64]()
        if iteration < initial_samples:
            for j in range(dimension):
                unit_point.append(rng.unit() * unit_upper[j])
        else:
            var model = GaussianProcess(
                points,
                scores,
                dimension=dimension,
                length_scale=length_scale,
                signal_variance=signal_variance,
                prior_mean=prior_mean,
                jitter=jitter,
            )
            var acquisition = _EIAcquisition(model^, best_score, exploration)
            var proposal = differential_evolution(
                acquisition,
                unit_lower,
                unit_upper,
                seed=rng.bits(),
                max_evaluations=acquisition_evaluations,
                population_size=acquisition_population,
            )
            unit_point = proposal.candidate.copy()
        var candidate = List[Float64](capacity=dimension)
        for j in range(dimension):
            candidate.append(
                (
                    lower_bounds[j]
                    + unit_point[j] * (upper_bounds[j] - lower_bounds[j])
                ).clamp(lower_bounds[j], upper_bounds[j])
            )
            # Model the actual representable point sent to the objective.
            if lower_bounds[j] != upper_bounds[j]:
                unit_point[j] = (candidate[j] - lower_bounds[j]) / (
                    upper_bounds[j] - lower_bounds[j]
                )
        var score = objective.evaluate(candidate)
        if not isfinite(score):
            raise Error("objective returned a nonfinite score")
        if iteration == 0 or score < best_score:
            best = candidate.copy()
            best_score = score
        if target_score and best_score <= target_score.value():
            return BayesianOptimizationResult(
                best^, best_score, iteration + 1, "target_reached"
            )
        points.append(unit_point^)
        scores.append(score)
    return BayesianOptimizationResult(
        best^, best_score, max_evaluations, "evaluation_budget"
    )
