"""Seeded scalar DE/rand/1/bin; see docs/differential-evolution.md."""
from std.random import Random
from std.math import isfinite
from std.sys import size_of


trait ContinuousObjective:
    """Minimization objective accepting a borrowed, nonempty Float64 vector.

    Return a finite score or raise. Calls may mutate objective state (for
    counters); deterministic results require scores to depend only on x and
    fixed objective data. The solver never retains references to x.
    """

    def evaluate(mut self, x: List[Float64]) raises -> Float64:
        ...


@fieldwise_init
struct DEResult(Copyable, Movable):
    """Owned best evaluated candidate and score, independent of all inputs.

    evaluations counts successful objective calls; generations counts completed
    trial sweeps (not initialization or a partial sweep). termination is either
    "evaluation_budget" or "target_reached". Copy O(D), move O(1), storage O(D).
    Fields are snapshots: later caller edits do not maintain their consistency.
    """

    var candidate: List[Float64]
    var score: Float64
    var evaluations: Int
    var generations: Int
    var termination: String


struct _DERandom:
    var _generator: Random[]

    def __init__(out self, seed: UInt64):
        self._generator = Random[](seed=seed)

    def bits(mut self) -> UInt64:
        var words = self._generator.step()
        return (UInt64(words[0]) << 32) | UInt64(words[1])

    def unit(mut self) -> Float64:
        return Float64(self.bits() >> 11) * Float64(1.0 / 9007199254740992.0)

    def below(mut self, bound: Int) -> Int:
        var n = UInt64(bound)
        var threshold = (UInt64(0) - n) % n
        var value = self.bits()
        while value < threshold:
            value = self.bits()
        return Int(value % n)


def _de_donors(
    mut rng: _DERandom, size: Int, target: Int
) -> Tuple[Int, Int, Int]:
    # Sample ranks in the remaining ordered indices, without donor retries.
    var excluded: List[Int] = [target]
    var donors = List[Int]()
    for remaining in range(size - 1, size - 4, -1):
        var index = rng.below(remaining)
        for entry in excluded:
            if index >= entry:
                index += 1
        donors.append(index)
        excluded.append(index)
        var j = len(excluded) - 1
        while j > 0 and excluded[j] < excluded[j - 1]:
            var previous = excluded[j - 1]
            excluded[j - 1] = excluded[j]
            excluded[j] = previous
            j -= 1
    return donors[0], donors[1], donors[2]


def differential_evolution[
    Objective: ContinuousObjective
](
    mut objective: Objective,
    lower_bounds: List[Float64],
    upper_bounds: List[Float64],
    *,
    seed: UInt64,
    max_evaluations: Int,
    population_size: Int = 40,
    mutation_factor: Float64 = 0.65,
    crossover_probability: Float64 = 0.5,
    target_score: Optional[Float64] = None,
) raises -> DEResult:
    """Minimize with synchronous DE/rand/1/bin and clamped bound repair.

    Require D>0 matching finite bounds, lower<=upper, finite interval widths,
    population_size>=4, budget>=population_size, 0<F<=2, 0<=CR<=1 and finite
    optional target. Invalid inputs raise before any evaluation. Degenerate
    bounds are allowed. Non-finite scores raise; objective errors propagate.
    Initialization counts toward the budget. Target checks follow every call,
    including initialization, and take precedence over budget exhaustion.
    Strict improvements replace parents; score ties preserve the first best.
    Inputs are borrowed unchanged; only the objective may be mutated. The
    result owns its candidate, with no escaping views or invalidation concerns.
    O(B*D + sum(objective costs)) expected work and O(P*D) storage; rejection
    sampling has no fixed worst-case draw bound. No global-optimum guarantee.
    Repeatability requires the same objective, inputs, compiler/FP settings.
    """
    var dimension = len(lower_bounds)
    if dimension == 0 or len(upper_bounds) != dimension:
        raise Error("bounds must have the same nonzero dimension")
    if population_size < 4 or max_evaluations < population_size:
        raise Error(
            "require population >= 4 and evaluation budget >= population"
        )
    if (
        not isfinite(mutation_factor)
        or mutation_factor <= 0
        or mutation_factor > 2
    ):
        raise Error("mutation factor must be finite and in (0, 2]")
    if (
        not isfinite(crossover_probability)
        or crossover_probability < 0
        or crossover_probability > 1
    ):
        raise Error("crossover probability must be finite and in [0, 1]")
    if target_score and not isfinite(target_score.value()):
        raise Error("target score must be finite")
    for j in range(dimension):
        var lower = lower_bounds[j]
        var upper = upper_bounds[j]
        if (
            not isfinite(lower)
            or not isfinite(upper)
            or lower > upper
            or not isfinite(upper - lower)
        ):
            raise Error("bounds must be ordered, finite, with finite width")
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    if (
        dimension > MAX_INT // size_of[Float64]() // population_size
        or population_size > MAX_INT // size_of[List[Float64]]()
    ):
        raise Error("population storage size overflows Int")

    var rng = _DERandom(seed)
    var population = List[List[Float64]](capacity=population_size)
    var scores = List[Float64](capacity=population_size)
    var best = List[Float64]()
    var best_score = Float64(0)
    var evaluations = 0
    var generations = 0
    for i in range(population_size):
        var candidate = List[Float64](capacity=dimension)
        for j in range(dimension):
            var lower = lower_bounds[j]
            var upper = upper_bounds[j]
            candidate.append(
                (lower + rng.unit() * (upper - lower)).clamp(lower, upper)
            )
        var score = objective.evaluate(candidate)
        evaluations += 1
        if not isfinite(score):
            raise Error("objective returned a non-finite score")
        if i == 0 or score < best_score:
            best = candidate.copy()
            best_score = score
        if target_score and best_score <= target_score.value():
            return DEResult(
                best^, best_score, evaluations, generations, "target_reached"
            )
        population.append(candidate^)
        scores.append(score)

    while evaluations < max_evaluations:
        var next_population = population.copy()
        for i in range(population_size):
            var a, b, c = _de_donors(rng, population_size, i)
            var forced = rng.below(dimension)
            var trial = population[i].copy()
            for j in range(dimension):
                var cross = rng.unit()
                if j == forced or cross < crossover_probability:
                    var mutant = population[a][j] + mutation_factor * (
                        population[b][j] - population[c][j]
                    )
                    # Finite parents and positive F can overflow to infinity,
                    # which clamp repairs to a finite endpoint.
                    trial[j] = mutant.clamp(lower_bounds[j], upper_bounds[j])
            var score = objective.evaluate(trial)
            evaluations += 1
            if not isfinite(score):
                raise Error("objective returned a non-finite score")
            if score < scores[i]:
                scores[i] = score
                next_population[i] = trial.copy()
            if score < best_score:
                best_score = score
                best = trial.copy()
            var completed = generations + Int(i == population_size - 1)
            if target_score and best_score <= target_score.value():
                return DEResult(
                    best^, best_score, evaluations, completed, "target_reached"
                )
            if evaluations == max_evaluations:
                return DEResult(
                    best^,
                    best_score,
                    evaluations,
                    completed,
                    "evaluation_budget",
                )
        population = next_population^
        generations += 1
    return DEResult(
        best^, best_score, evaluations, generations, "evaluation_budget"
    )
