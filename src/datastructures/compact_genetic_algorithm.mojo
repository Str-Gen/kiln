"""Scalar compact GA; see docs/compact-genetic-algorithm.md."""

from std.math import isfinite
from std.sys import size_of
from .dynamic_bitset import DynamicBitSet
from .differential_evolution import _DERandom


trait CompactGAObjective:
    """Minimization score for a borrowed, possibly empty bitset.

    Return a finite Float64 or raise. The solver retains no borrowed views.
    Counters may mutate; repeatability requires scores to depend only on the
    candidate and fixed objective data. Objective costs are additional.
    """

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        ...


@fieldwise_init
struct CGAResult(Copyable, Movable):
    """Independent owned snapshots; copy O(D+1), move O(1), storage O(D+1).

    candidate is the first best evaluated point, score its score. probabilities
    is the model after `iterations` complete pairs (including tied pairs).
    evaluations counts successful calls. termination is "target_reached" or
    "evaluation_budget". Editing fields does not maintain their consistency.
    No public views escape, so there are no invalidation obligations.
    """

    var candidate: DynamicBitSet
    var score: Float64
    var probabilities: List[Float64]
    var evaluations: Int
    var iterations: Int
    var termination: String


def compact_genetic_algorithm[
    Objective: CompactGAObjective
](
    mut objective: Objective,
    dimension: Int,
    *,
    seed: UInt64,
    max_evaluations: Int,
    virtual_population_size: Int = 50,
    probability_margin: Float64 = 0.0,
    target_score: Optional[Float64] = None,
) raises -> CGAResult:
    """Learn independent Bernoulli frequencies using pairwise selection.

    Require D>=0, budget>=1, 1<=K<=2**52, finite 0<=margin<=0.5 and
    finite optional target. Reject invalid arguments before evaluating.
    Start at 0.5; sample two points from the same model. The lower-scoring
    point wins (first on ties); move differing frequencies by 1/K toward
    its bits and clamp to [margin, 1-margin]. Scores must be finite;
    objective errors propagate, without undoing objective side effects.
    Complete the pair update before checking its second score's target.
    After the first score, a target/budget stop leaves the model unchanged.
    Targets take precedence over budget; first best wins score ties.
    Empty bitsets are valid and still consume the requested calls.
    Only objective state mutates; the result owns all data. Worst-case
    O(B*(D+1) + sum(evaluation costs)) work, O(D+1) storage, assuming
    constant-cost arithmetic/allocation per element. No optimum guarantee.
    Repeatability requires identical inputs, objective, compiler/FP settings.
    """
    if dimension < 0 or dimension > Int.MAX // size_of[Float64]():
        raise Error("dimension must be nonnegative and fit probability storage")
    if max_evaluations < 1:
        raise Error("evaluation budget must be positive")
    if virtual_population_size < 1 or virtual_population_size > (1 << 52):
        raise Error("virtual population size must be in [1, 2**52]")
    if (
        not isfinite(probability_margin)
        or probability_margin < 0
        or probability_margin > 0.5
    ):
        raise Error("probability margin must be finite and in [0, 0.5]")
    if target_score and not isfinite(target_score.value()):
        raise Error("target score must be finite")

    var probabilities = List[Float64](capacity=dimension)
    for _ in range(dimension):
        probabilities.append(0.5)
    var rng = _DERandom(seed)
    var step = 1.0 / Float64(virtual_population_size)
    var first = DynamicBitSet()
    var first_score = Float64(0)
    var best = DynamicBitSet()
    var best_score = Float64(0)
    var evaluations = 0
    var iterations = 0
    var termination = String("evaluation_budget")
    while evaluations < max_evaluations:
        var candidate = DynamicBitSet(dimension)
        for j in range(dimension):
            candidate.set(j, rng.unit() < probabilities[j])
        var score = objective.evaluate(candidate)
        if not isfinite(score):
            raise Error("objective returned a non-finite score")
        evaluations += 1
        if evaluations == 1 or score < best_score:
            best = candidate.copy()
            best_score = score
        if evaluations % 2 == 0:
            var first_wins = first_score <= score
            for j in range(dimension):
                var first_bit = first.test(j)
                var second_bit = candidate.test(j)
                if first_bit != second_bit:
                    var delta = step
                    if first_bit != first_wins:
                        delta = -step
                    probabilities[j] = (probabilities[j] + delta).clamp(
                        probability_margin, 1.0 - probability_margin
                    )
            iterations += 1
        else:
            first = candidate^
            first_score = score
        if target_score and best_score <= target_score.value():
            termination = "target_reached"
            break
    return CGAResult(
        best^, best_score, probabilities^, evaluations, iterations, termination^
    )
