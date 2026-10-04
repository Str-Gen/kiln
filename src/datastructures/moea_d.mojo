"""Scalar MOEA/D with Tchebycheff decomposition; see docs/moea-d.md."""
from std.math import isfinite
from .differential_evolution import _DERandom
from .nsga_ii import NSGAProblem, _validate_row


@fieldwise_init
struct MOEADResult[T: Copyable & Deinitable](Copyable, Movable):
    """Owned subproblem population, scores and historical ideal point.

    Slot i corresponds to input weight i; survivors need not be nondominated.
    evaluations includes initialization; generations counts complete sweeps only.
    Copy/storage O(P*M) plus genome storage/copy costs; move O(1). Editable
    independent snapshots, with no views or maintained invariants after edits.
    """

    var population: List[Self.T]
    var scores: List[List[Float64]]
    var ideal: List[Float64]
    var evaluations: Int
    var generations: Int


def _moead_weights(
    weights: List[List[Float64]], count: Int
) raises -> List[List[Float64]]:
    var normalized = List[List[Float64]]()
    for row in weights:
        _validate_row(row, count)
        var largest = Float64(0)
        for value in row:
            if value < 0:
                raise Error("weights must be nonnegative")
            largest = max(largest, value)
        if largest == 0:
            raise Error("weight rows must be nonzero")
        var scaled = List[Float64]()
        var total = Float64(0)
        for value in row:
            scaled.append(value / largest)
            total += scaled[len(scaled) - 1]
        for j in range(count):
            scaled[j] /= total
        normalized.append(scaled^)
    return normalized^


def _moead_neighbors(
    weights: List[List[Float64]], size: Int
) -> List[List[Int]]:
    var neighborhoods = List[List[Int]]()
    var p = len(weights)
    for i in range(p):
        var distances = List[Float64](length=p, fill=0)
        var used = List[Bool](length=p, fill=False)
        for j in range(p):
            for k in range(len(weights[i])):
                var delta = weights[i][k] - weights[j][k]
                distances[j] += delta * delta
        # Always include self, even with duplicate weight rows.
        var neighbors: List[Int] = [i]
        used[i] = True
        for _ in range(1, size):
            var best = -1
            for j in range(p):
                if not used[j]:
                    if best < 0 or distances[j] < distances[best]:
                        best = j
            used[best] = True
            neighbors.append(best)
        neighborhoods.append(neighbors^)
    return neighborhoods^


def _moead_scalar(
    scores: List[Float64], weights: List[Float64], ideal: List[Float64]
) raises -> Float64:
    var result = Float64(0)
    for k in range(len(scores)):
        # A positive floor keeps endpoint subproblems sensitive to every axis.
        var weight = max(weights[k], Float64(1e-6))
        var delta = scores[k] - ideal[k]
        var term = weight * delta
        if not isfinite(delta):
            term = weight * scores[k] - weight * ideal[k]
        if not isfinite(term):
            raise Error("weighted objective distance overflow; rescale scores")
        result = max(result, term)
    return result


def moea_d[
    Problem: NSGAProblem
](
    mut problem: Problem,
    initial_population: List[Problem.Genome],
    weights: List[List[Float64]],
    *,
    objective_count: Int,
    neighborhood_size: Int,
    seed: UInt64,
    max_evaluations: Int,
) raises -> MOEADResult[Problem.Genome]:
    """Minimize M objectives with P fixed, neighboring scalar subproblems.

    Require P>=2, M>=1, budget>=P, 1<=T<=P and P finite, nonnegative,
    nonzero M-dimensional weight rows; validate before callbacks. Empty inputs
    raise. Normalize weight rows to sum one. Visit slots in index order; draw
    two neighbors with replacement, breed/evaluate one child, update historical
    ideal, then replace every neighbor on <= Tchebycheff score. Updates are
    immediate, including the final partial sweep. Zero/tiny weights use 1e-6.
    Inputs remain unchanged, problem callbacks may mutate/raise. Result owns
    copies. Nonfinite/wrong-sized scores and scalar overflow raise; callback
    side effects are not rolled back. No convergence guarantee or archive.

    Setup O(P²*(M+T)); each child O(T*M), plus callbacks and up to T genome
    copies/destructions. Random bounded draws have expected O(1) cost. Space
    O(P*(M+T)) plus genomes. See docs for numerical and reproducibility limits.
    """
    var p = len(initial_population)
    if p < 2 or objective_count < 1 or max_evaluations < p:
        raise Error("require P >= 2, M >= 1 and budget >= P")
    if len(weights) != p or neighborhood_size < 1 or neighborhood_size > p:
        raise Error("require P weight rows and 1 <= neighborhood size <= P")
    var normalized = _moead_weights(weights, objective_count)
    var neighbors = _moead_neighbors(normalized, neighborhood_size)
    var population = initial_population.copy()
    var scores = List[List[Float64]]()
    for candidate in population:
        var row = problem.evaluate(candidate)
        _validate_row(row, objective_count)
        scores.append(row^)
    var ideal = scores[0].copy()
    for row in scores:
        for k in range(objective_count):
            ideal[k] = min(ideal[k], row[k])
    var evaluations = p
    var generations = 0
    var rng = _DERandom(seed)
    while evaluations < max_evaluations:
        var count = min(p, max_evaluations - evaluations)
        for i in range(count):
            var a = neighbors[i][rng.below(neighborhood_size)]
            var b = neighbors[i][rng.below(neighborhood_size)]
            var child = problem.breed(population[a], population[b], rng.bits())
            var row = problem.evaluate(child)
            _validate_row(row, objective_count)
            evaluations += 1
            for k in range(objective_count):
                ideal[k] = min(ideal[k], row[k])
            for j in neighbors[i]:
                if _moead_scalar(row, normalized[j], ideal) <= _moead_scalar(
                    scores[j], normalized[j], ideal
                ):
                    population[j] = child.copy()
                    scores[j] = row.copy()
        if count == p:
            generations += 1
    return MOEADResult[Problem.Genome](
        population^, scores^, ideal^, evaluations, generations
    )
