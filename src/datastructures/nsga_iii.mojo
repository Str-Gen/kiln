"""Scalar fixed-direction NSGA-III; see docs/nsga-iii.md for conventions."""
from std.math import isfinite, sqrt, inf
from .differential_evolution import _DERandom
from .nsga_ii import NSGAProblem, NSGAResult, pareto_ranking, _validate_row


def _unit_directions(
    points: List[List[Float64]], m: Int
) raises -> List[List[Float64]]:
    if len(points) == 0:
        raise Error("require at least one reference direction")
    var result = List[List[Float64]]()
    for point in points:
        _validate_row(point, m)
        var scale = Float64(0)
        for x in point:
            if x < 0:
                raise Error("reference directions must be nonnegative")
            scale = max(scale, x)
        if scale == 0:
            raise Error("reference directions must be nonzero")
        var row = List[Float64]()
        var norm = Float64(0)
        for x in point:
            var value = x / scale
            row.append(value)
            norm += value * value
        norm = sqrt(norm)
        for j in range(m):
            row[j] /= norm
        result.append(row^)
    return result^


def _normalize(scores: List[List[Float64]]) -> List[List[Float64]]:
    # A common positive scale preserves ASF ordering while avoiding overflow.
    var n = len(scores)
    var m = len(scores[0])
    var scale = Float64(0)
    for row in scores:
        for x in row:
            scale = max(scale, abs(x))
    if scale == 0:
        scale = 1
    var ideal = List[Float64](length=m, fill=inf[.float64]())
    for row in scores:
        for j in range(m):
            ideal[j] = min(ideal[j], row[j] / scale)
    var translated = List[List[Float64]]()
    var maxima = List[Float64](length=m, fill=0)
    for row in scores:
        var shifted = List[Float64]()
        for j in range(m):
            var value = max(Float64(0), row[j] / scale - ideal[j])
            shifted.append(value)
            maxima[j] = max(maxima[j], value)
        translated.append(shifted^)
    var matrix = List[List[Float64]]()
    for axis in range(m):
        var best = inf[.float64]()
        var extreme = 0
        for i in range(n):
            var asf = Float64(0)
            for j in range(m):
                asf = max(
                    asf,
                    translated[i][j]
                    / (Float64(1) if j == axis else Float64(1e-6)),
                )
            if asf < best:
                best = asf
                extreme = i
        var row = translated[extreme].copy()
        row.append(1)
        matrix.append(row^)
    # Solve E*x=1 with partial pivoting; intercepts are 1/x.
    var valid = True
    for column in range(m):
        var pivot = column
        for row in range(column + 1, m):
            if abs(matrix[row][column]) > abs(matrix[pivot][column]):
                pivot = row
        if abs(matrix[pivot][column]) <= 1e-12:
            valid = False
            break
        for j in range(m + 1):
            var saved = matrix[column][j]
            matrix[column][j] = matrix[pivot][j]
            matrix[pivot][j] = saved
        var divisor = matrix[column][column]
        for j in range(column, m + 1):
            matrix[column][j] /= divisor
        for row in range(m):
            if row == column:
                continue
            var factor = matrix[row][column]
            for j in range(column, m + 1):
                matrix[row][j] -= factor * matrix[column][j]
    var denominators = maxima.copy()
    if valid:
        for j in range(m):
            var coefficient = matrix[j][m]
            if not isfinite(coefficient) or coefficient <= 0:
                valid = False
                break
            var intercept = Float64(1) / coefficient
            if (
                not isfinite(intercept)
                or intercept <= 1e-12
                or maxima[j] / intercept > 1e12
            ):
                valid = False
                break
            denominators[j] = intercept
    if not valid:
        denominators = maxima.copy()
    for i in range(n):
        for j in range(m):
            translated[i][j] = translated[i][j] / denominators[
                j
            ] if denominators[j] > 0 else Float64(0)
    return translated^


def _select(
    scores: List[List[Float64]],
    count: Int,
    directions: List[List[Float64]],
    mut rng: _DERandom,
) raises -> List[Int]:
    var ranking = pareto_ranking(scores)
    var selected = List[Int]()
    if count == 0:
        return selected^
    var boundary = List[Int]()
    var rank = 0
    while len(selected) < count:
        boundary = List[Int]()
        for i in range(len(scores)):
            if ranking.ranks[i] == rank:
                boundary.append(i)
        if len(selected) + len(boundary) > count:
            break
        for i in boundary:
            selected.append(i)
        rank += 1
    if len(selected) == count:
        return selected^
    var indices = selected.copy()
    for i in boundary:
        indices.append(i)
    var relevant = List[List[Float64]]()
    for i in indices:
        relevant.append(scores[i].copy())
    var normalized = _normalize(relevant)
    var association = List[Int]()
    var distance = List[Float64]()
    var occupancy = List[Int](length=len(directions), fill=0)
    for i in range(len(indices)):
        var nearest = 0
        var best = inf[.float64]()
        for r in range(len(directions)):
            var projection = Float64(0)
            for j in range(len(directions[r])):
                projection += normalized[i][j] * directions[r][j]
            var squared = Float64(0)
            for j in range(len(directions[r])):
                var residual = normalized[i][j] - projection * directions[r][j]
                squared += residual * residual
            if squared < best:
                best = squared
                nearest = r
        association.append(nearest)
        distance.append(best)
        if i < len(selected):
            occupancy[nearest] += 1
    var accepted = len(selected)
    var used = List[Bool](length=len(indices), fill=False)
    var active = List[Bool](length=len(directions), fill=True)
    while len(selected) < count:
        var niches = List[Int]()
        var least = len(scores) + 1
        for r in range(len(directions)):
            if not active[r]:
                continue
            if occupancy[r] < least:
                least = occupancy[r]
                niches = List[Int]()
            if occupancy[r] == least:
                niches.append(r)
        var niche = niches[rng.below(len(niches))]
        var candidates = List[Int]()
        for i in range(accepted, len(indices)):
            if not used[i] and association[i] == niche:
                candidates.append(i)
        if len(candidates) == 0:
            active[niche] = False
            continue
        var chosen = candidates[0]
        if occupancy[niche] == 0:
            for i in candidates:
                if distance[i] < distance[chosen]:
                    chosen = i
        else:
            chosen = candidates[rng.below(len(candidates))]
        selected.append(indices[chosen])
        used[chosen] = True
        occupancy[niche] += 1
    return selected^


def nsga_iii_select(
    scores: List[List[Float64]],
    reference_points: List[List[Float64]],
    *,
    count: Int,
    seed: UInt64,
) raises -> List[Int]:
    """Return count distinct input indices by rank and reference-direction niching.

    Require 0<=count<=N and nonempty, finite nonnegative, nonzero reference rows
    of one positive dimension M; scores must have M finite minimization values.
    Empty scores permit count=0 but still validate references. Inputs unchanged;
    output owns indices. Duplicates allowed. Complete fronts precede the split
    front. Exact distance ties use input/reference order; niche and occupied-
    niche choices use seeded Philox. Current-set normalization and degeneracy
    rules, O(MN²+NM²+M³+NMR+R²) time and storage bounds: docs/nsga-iii.md.
    """
    if count < 0 or count > len(scores):
        raise Error("survivor count outside input bounds")
    if len(reference_points) == 0 or len(reference_points[0]) == 0:
        raise Error("require nonempty reference vectors")
    var m = len(reference_points[0])
    var directions = _unit_directions(reference_points, m)
    for row in scores:
        _validate_row(row, m)
    var rng = _DERandom(seed)
    return _select(scores, count, directions, rng)


def nsga_iii[
    Problem: NSGAProblem
](
    mut problem: Problem,
    initial_population: List[Problem.Genome],
    reference_points: List[List[Float64]],
    *,
    objective_count: Int,
    seed: UInt64,
    max_evaluations: Int,
) raises -> NSGAResult[Problem.Genome]:
    """Run the scalar fixed-direction, current-set-normalized NSGA-III variant.

    Require P>=2, M>=1, budget>=P and valid M-dimensional references before any
    callbacks. Uniform parent draws with replacement; breed/evaluate use the
    NSGAProblem contract. Full or partial batches undergo reference niching.
    Exactly budget evaluations on success. Inputs borrowed unchanged; result
    owns snapshots; callback errors propagate. Returned crowding is diagnostic,
    never used in selection. Costs and floating-point rules: docs/nsga-iii.md.
    """
    var p = len(initial_population)
    if p < 2 or objective_count < 1 or max_evaluations < p:
        raise Error("require P >= 2, M >= 1 and budget >= P")
    var directions = _unit_directions(reference_points, objective_count)
    var population = initial_population.copy()
    var scores = List[List[Float64]]()
    for candidate in population:
        var row = problem.evaluate(candidate)
        _validate_row(row, objective_count)
        scores.append(row^)
    var evaluations = p
    var generations = 0
    var rng = _DERandom(seed)
    while evaluations < max_evaluations:
        var combined = population.copy()
        var combined_scores = scores.copy()
        var count = min(p, max_evaluations - evaluations)
        for _ in range(count):
            var a = rng.below(p)
            var b = rng.below(p)
            var child = problem.breed(population[a], population[b], rng.bits())
            var row = problem.evaluate(child)
            _validate_row(row, objective_count)
            combined.append(child^)
            combined_scores.append(row^)
            evaluations += 1
        var indices = _select(combined_scores, p, directions, rng)
        population = List[Problem.Genome]()
        scores = List[List[Float64]]()
        for i in indices:
            population.append(combined[i].copy())
            scores.append(combined_scores[i].copy())
        generations += 1
    var ranking = pareto_ranking(scores)
    return NSGAResult[Problem.Genome](
        population^, scores^, ranking^, evaluations, generations
    )
