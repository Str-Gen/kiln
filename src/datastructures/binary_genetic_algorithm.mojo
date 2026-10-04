"""Scalar elitist binary evolution; see docs/binary-genetic-algorithm.md."""

from std.math import isfinite
from std.sys import size_of
from .dynamic_bitset import DynamicBitSet
from ._optimization_random import _OptimizationRandom


trait BinaryObjective:
    """Minimize a finite score over an immutable borrowed bitset.

    evaluate may update counters and may raise. Repeatability and cached elite
    scores require scores to depend only on the genome and fixed objective data.
    Use finite penalties for infeasible subsets; no reference is retained.
    """

    def evaluate(mut self, candidate: DynamicBitSet) raises -> Float64:
        ...


@fieldwise_init
struct BinaryGAResult(Copyable, Movable):
    """Owned first best evaluated genome and bookkeeping snapshots.

    evaluations includes initialization; generations counts complete batches
    of P-1 offspring. termination is "target_reached" or "evaluation_budget".
    Copy/storage O(ceil(D/64)+1), move O(1). Editing fields does not recompute
    other fields. No input borrows escape and no public handles are invalidated.
    """

    var candidate: DynamicBitSet
    var score: Float64
    var evaluations: Int
    var generations: Int
    var termination: String


def _tournament(
    mut rng: _OptimizationRandom, scores: List[Float64], size: Int
) -> Int:
    var winner = rng.below(len(scores))
    for _ in range(1, size):
        var challenger = rng.below(len(scores))
        if scores[challenger] < scores[winner]:
            winner = challenger
    return winner


def binary_genetic_algorithm[
    Objective: BinaryObjective
](
    mut objective: Objective,
    genome_size: Int,
    *,
    seed: UInt64,
    max_evaluations: Int,
    population_size: Int = 40,
    tournament_size: Int = 3,
    crossover_probability: Float64 = 0.8,
    mutation_probability: Optional[Float64] = None,
    target_score: Optional[Float64] = None,
) raises -> BinaryGAResult:
    """Minimize with tournaments, one-point crossover, mutation and one elite.

    Require D>=0, P>=2, tournament_size>=1, budget>=P, finite probabilities in
    [0,1], and finite optional target. Default mutation is 1/D (0 for D=0).
    Empty genomes are valid. Invalid arguments raise before objective calls;
    non-finite scores raise and objective errors propagate. Exactly B calls
    occur unless a target is reached or an error occurs. Target checks follow
    every call and precede budget checks. Equal scores preserve the first best.
    Only objective state is mutated. The result owns independent storage.
    Expected O(B*(D+T+1) + objective costs) time, O(P*(ceil(D/64)+1)) memory;
    bounded random sampling has no fixed worst-case draw count. Heuristic only:
    no optimality guarantee. See the contract for random draw order and ties.
    """
    if genome_size < 0:
        raise Error("genome size must be nonnegative")
    if population_size < 2 or max_evaluations < population_size:
        raise Error("require population >= 2 and budget >= population")
    if tournament_size < 1:
        raise Error("tournament size must be positive")
    var mutation = Float64(0)
    if genome_size > 0:
        mutation = 1.0 / Float64(genome_size)
    if mutation_probability:
        mutation = mutation_probability.value()
    if (
        not isfinite(mutation)
        or mutation < 0
        or mutation > 1
        or not isfinite(crossover_probability)
        or crossover_probability < 0
        or crossover_probability > 1
    ):
        raise Error("probabilities must be finite and in [0, 1]")
    if target_score and not isfinite(target_score.value()):
        raise Error("target score must be finite")
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    var words = genome_size // 64 + Int(genome_size % 64 != 0)
    if (
        words > MAX_INT // size_of[UInt64]() // population_size
        or population_size > MAX_INT // size_of[DynamicBitSet]()
    ):
        raise Error("population storage size overflows Int")

    var rng = _OptimizationRandom(seed)
    var population = List[DynamicBitSet](capacity=population_size)
    var scores = List[Float64](capacity=population_size)
    var best = DynamicBitSet()
    var best_score = Float64(0)
    var evaluations = 0
    var generations = 0
    while evaluations < max_evaluations:
        var next_population = List[DynamicBitSet](capacity=population_size)
        var next_scores = List[Float64](capacity=population_size)
        var initializing = evaluations == 0
        if not initializing:
            # The first minimum remains an unchanged, unevaluated elite.
            next_population.append(best.copy())
            next_scores.append(best_score)
        while len(next_population) < population_size:
            var candidate = DynamicBitSet(genome_size)
            if initializing:
                for j in range(genome_size):
                    candidate.set(j, rng.unit() < 0.5)
            else:
                var a = _tournament(rng, scores, tournament_size)
                var b = _tournament(rng, scores, tournament_size)
                var cross = rng.unit() < crossover_probability
                var cut = genome_size
                if cross and genome_size > 1:
                    cut = 1 + rng.below(genome_size - 1)
                for j in range(genome_size):
                    var parent = a
                    if j >= cut:
                        parent = b
                    var bit = population[parent].test(j)
                    if rng.unit() < mutation:
                        bit = not bit
                    candidate.set(j, bit)
            var score = objective.evaluate(candidate)
            evaluations += 1
            if not isfinite(score):
                raise Error("objective returned a non-finite score")
            if evaluations == 1 or score < best_score:
                best = candidate.copy()
                best_score = score
            next_population.append(candidate^)
            next_scores.append(score)
            var completed = generations + Int(
                not initializing and len(next_population) == population_size
            )
            var reached = False
            if target_score:
                reached = best_score <= target_score.value()
            if reached or evaluations == max_evaluations:
                var termination = String("evaluation_budget")
                if reached:
                    termination = "target_reached"
                return BinaryGAResult(
                    best^, best_score, evaluations, completed, termination^
                )
        population = next_population^
        scores = next_scores^
        if not initializing:
            generations += 1
    # Validation ensures initialization always evaluates at least one genome.
    raise Error("unreachable evaluation budget")
