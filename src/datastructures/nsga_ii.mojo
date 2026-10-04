"""Scalar elitist NSGA-II with generic genomes; see docs/nsga-ii.md."""
from std.math import isfinite, inf
from .differential_evolution import _DERandom


trait NSGAProblem:
    """Deterministic minimization scores and domain-specific variation.

    evaluate returns M finite scores; breed returns one owned feasible child.
    Inputs are borrowed unchanged. breed receives a fresh seed for its own
    random stream. Methods may raise and mutate counters; costs are additional
    to solver bounds. Feasibility and variation semantics belong to the policy.
    """

    comptime Genome: Copyable & Deinitable

    def evaluate(mut self, candidate: Self.Genome) raises -> List[Float64]:
        ...

    def breed(
        mut self, a: Self.Genome, b: Self.Genome, seed: UInt64
    ) raises -> Self.Genome:
        ...


@fieldwise_init
struct ParetoRanking(Copyable, Movable):
    """Owned per-input zero-based ranks and crowding distances.

    Copy/storage O(N); move O(1). Edits do not maintain consistency.
    """

    var ranks: List[Int]
    var crowding: List[Float64]


def _dominates(a: List[Float64], b: List[Float64]) -> Bool:
    var strict = False
    for j in range(len(a)):
        if a[j] > b[j]:
            return False
        strict = strict or a[j] < b[j]
    return strict


def pareto_ranking(scores: List[List[Float64]]) raises -> ParetoRanking:
    """Rank finite, equally sized nonempty minimization vectors.

    Empty input returns empty arrays; malformed rows raise. No mutation/views.
    O(M*N² + N²) worst-case time, O(N²+N) auxiliary space. Equal vectors never
    dominate. Stable index ties; constant objectives contribute zero crowding;
    nonconstant objective endpoints have infinite crowding. See full contract
    for overflow-safe normalization and duplicate handling.
    """
    var n = len(scores)
    var result = ParetoRanking(
        List[Int](length=n, fill=0), List[Float64](length=n, fill=0)
    )
    if n == 0:
        return result^
    var m = len(scores[0])
    if m == 0:
        raise Error("objective vectors must be nonempty")
    for row in scores:
        if len(row) != m:
            raise Error("objective dimensions differ")
        for value in row:
            if not isfinite(value):
                raise Error("objectives must be finite")
    var edges = List[List[Int]]()
    var counts = List[Int](length=n, fill=0)
    for i in range(n):
        edges.append(List[Int]())
        for j in range(n):
            if _dominates(scores[i], scores[j]):
                edges[i].append(j)
                counts[j] += 1
    var front = List[Int]()
    for i in range(n):
        if counts[i] == 0:
            front.append(i)
    var rank = 0
    while len(front) > 0:
        for i in front:
            result.ranks[i] = rank
        for axis in range(m):
            var order = front.copy()
            # Stable insertion sort gives a simple scalar O(M*N²) baseline.
            for k in range(1, len(order)):
                var key = order[k]
                var j = k
                while j > 0:
                    var prev = order[j - 1]
                    if scores[prev][axis] < scores[key][axis] or (
                        scores[prev][axis] == scores[key][axis] and prev < key
                    ):
                        break
                    order[j] = prev
                    j -= 1
                order[j] = key
            var low = scores[order[0]][axis]
            var high = scores[order[len(order) - 1]][axis]
            if low == high:
                continue
            result.crowding[order[0]] = inf[.float64]()
            result.crowding[order[len(order) - 1]] = inf[.float64]()
            for k in range(1, len(order) - 1):
                var left = scores[order[k - 1]][axis]
                var right = scores[order[k + 1]][axis]
                var width = high - low
                var gap = right - left
                if not isfinite(width):
                    width = high * 0.5 - low * 0.5
                    gap = right * 0.5 - left * 0.5
                result.crowding[order[k]] += gap / width
        var following = List[Int]()
        for i in front:
            for j in edges[i]:
                counts[j] -= 1
                if counts[j] == 0:
                    following.append(j)
        front = following^
        rank += 1
    return result^


def _preferred(a: Int, b: Int, ranking: ParetoRanking) -> Bool:
    if ranking.ranks[a] != ranking.ranks[b]:
        return ranking.ranks[a] < ranking.ranks[b]
    if ranking.crowding[a] != ranking.crowding[b]:
        return ranking.crowding[a] > ranking.crowding[b]
    return a < b


def _tournament(mut rng: _DERandom, ranking: ParetoRanking) -> Int:
    var a = rng.below(len(ranking.ranks))
    var b = rng.below(len(ranking.ranks))
    return a if _preferred(a, b, ranking) else b


@fieldwise_init
struct NSGAResult[T: Copyable & Deinitable](Copyable, Movable):
    """Owned final population, scores and ranking (rank zero is its Pareto set).

    evaluations includes initialization; generations counts survivor selections,
    including a final partial offspring batch. Copy costs proportional to owned
    data plus genome copies; move O(1). Fields are editable independent snapshots.
    """

    var population: List[Self.T]
    var scores: List[List[Float64]]
    var ranking: ParetoRanking
    var evaluations: Int
    var generations: Int


def nsga_ii[
    Problem: NSGAProblem
](
    mut problem: Problem,
    initial_population: List[Problem.Genome],
    *,
    objective_count: Int,
    seed: UInt64,
    max_evaluations: Int,
) raises -> NSGAResult[Problem.Genome]:
    """Run seeded NSGA-II with rank/crowding binary tournaments and elitism.

    Require P>=2, M>0, budget>=P; errors precede callbacks. Minimize all M
    objectives; nonfinite/wrong-sized outputs raise, callback errors propagate.
    Evaluate initialization once, then up to P children per synchronous batch;
    select P from parents plus children, including a partial final batch.
    Parents precede children for deterministic exact ties. Recompute ranking on
    survivors for mating and output. No convergence guarantee. Inputs unchanged;
    problem may mutate; result owns copies. See docs for costs and reproducibility.
    """
    var p = len(initial_population)
    if p < 2 or objective_count < 1 or max_evaluations < p:
        raise Error("require P >= 2, M >= 1 and budget >= P")
    var population = initial_population.copy()
    var scores = List[List[Float64]]()
    var evaluations = 0
    for candidate in population:
        var row = problem.evaluate(candidate)
        _validate_row(row, objective_count)
        scores.append(row^)
        evaluations += 1
    var ranking = pareto_ranking(scores)
    var rng = _DERandom(seed)
    var generations = 0
    while evaluations < max_evaluations:
        var combined = population.copy()
        var combined_scores = scores.copy()
        var count = min(p, max_evaluations - evaluations)
        for _ in range(count):
            var a = _tournament(rng, ranking)
            var b = _tournament(rng, ranking)
            var child = problem.breed(population[a], population[b], rng.bits())
            var row = problem.evaluate(child)
            _validate_row(row, objective_count)
            combined.append(child^)
            combined_scores.append(row^)
            evaluations += 1
        var combined_ranking = pareto_ranking(combined_scores)
        var order = List[Int]()
        for i in range(len(combined)):
            order.append(i)
            var j = i
            while j > 0 and _preferred(
                order[j], order[j - 1], combined_ranking
            ):
                var previous = order[j - 1]
                order[j - 1] = order[j]
                order[j] = previous
                j -= 1
        population = List[Problem.Genome]()
        scores = List[List[Float64]]()
        for i in range(p):
            population.append(combined[order[i]].copy())
            scores.append(combined_scores[order[i]].copy())
        ranking = pareto_ranking(scores)
        generations += 1
    return NSGAResult[Problem.Genome](
        population^, scores^, ranking^, evaluations, generations
    )


def _validate_row(row: List[Float64], count: Int) raises:
    if len(row) != count:
        raise Error("objective dimensions differ")
    for value in row:
        if not isfinite(value):
            raise Error("objectives must be finite")
