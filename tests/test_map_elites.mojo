from std.collections import Span
from std.math import inf, nan
from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import (
    MAPElitesArchive,
    MAPElitesEvaluation,
    MAPElitesGrid,
    MAPElitesProblem,
    map_elites,
    NEATGenome,
    NEATInnovationTracker,
)


def test_grid_boundaries_and_validation() raises:
    var grid = MAPElitesGrid([-2.0, 0.0], [2.0, 6.0], [4, 3])
    assert_equal(grid.dimensions(), 2)
    assert_equal(grid.cell_count(), 12)
    assert_equal(grid.cell_index([-2.0, 0.0]), 0)
    assert_equal(grid.cell_index([-1.0, 2.0]), 4)
    var padded: Array[Float64, 3] = [99.0, -1.0, 2.0]
    assert_equal(grid.cell_index(Span(padded).as_imm()[1:3]), 4)
    assert_equal(grid.cell_index([2.0, 6.0]), 11)
    assert_equal(grid.cell_index([0.0, 1.999999999]), 6)
    assert_equal(grid.cell_index([-2.00001, 0.0]), -1)
    assert_equal(grid.cell_index([0.0, 6.00001]), -1)
    with assert_raises():
        _ = grid.cell_index([0.0])
    with assert_raises():
        _ = grid.cell_index([99.0, nan[.float64]()])
    with assert_raises():
        _ = grid.cell_index([inf[.float64](), 0.0])
    with assert_raises():
        _ = MAPElitesGrid([], [], [])
    with assert_raises():
        _ = MAPElitesGrid([0.0], [1.0], [])
    with assert_raises():
        _ = MAPElitesGrid([0.0], [0.0], [1])
    with assert_raises():
        _ = MAPElitesGrid([0.0], [1.0], [0])
    with assert_raises():
        _ = MAPElitesGrid([0.0], [1.0], [-1])
    with assert_raises():
        _ = MAPElitesGrid([0.0], [inf[.float64]()], [1])
    with assert_raises():
        _ = MAPElitesGrid([nan[.float64]()], [1.0], [1])
    with assert_raises():
        _ = MAPElitesGrid([-1.7e308], [1.7e308], [1])
    with assert_raises():
        _ = MAPElitesGrid([0.0], [1.0], [Int.MAX])
    with assert_raises():
        _ = MAPElitesGrid([0.0, 0.0], [1.0, 1.0], [9007199254740992, 1024])
    var huge = MAPElitesGrid([0.0], [1.0], [9007199254740992])
    assert_equal(huge.cell_index([1.0]), 9007199254740991)
    var tiny = MAPElitesGrid([0.0], [1e-300], [2])
    assert_equal(tiny.cell_index([5e-301]), 1)
    var single = MAPElitesGrid([-1.0], [1.0], [1])
    assert_equal(single.cell_index([1.0]), 0)


def test_archive_ownership_and_errors() raises:
    var lower: List[Float64] = [0.0]
    var grid = MAPElitesGrid(lower, [2.0], [2])
    lower[0] = 10
    var archive = MAPElitesArchive[List[Int]](grid)
    assert_equal(archive.size(), 0)
    assert_equal(archive.coverage(), 0)
    assert_equal(len(archive.occupied_cells()), 0)
    assert_false(archive.contains(0))
    with assert_raises():
        _ = archive.sample(0)
    with assert_raises():
        _ = archive.elite(0)
    with assert_raises():
        _ = archive.sample_ref(0).fitness
    with assert_raises():
        _ = archive.elite_ref(0).fitness
    with assert_raises():
        _ = archive.contains(-1)
    with assert_raises():
        _ = archive.elite(2)
    var genome: List[Int] = [1, 2]
    var evaluation = MAPElitesEvaluation(-3, [0.5])
    assert_true(archive.insert(genome, evaluation))
    genome[0] = 99
    evaluation.descriptor[0] = 1.5
    assert_equal(archive.elite(0).genome[0], 1)
    assert_equal(archive.elite(0).descriptor[0], 0.5)
    ref entry = archive.elite_ref(0)
    assert_equal(entry.genome[0], 1)
    assert_equal(entry.descriptor[0], 0.5)
    assert_false(archive.insert(genome, MAPElitesEvaluation(-3, [0.5])))
    assert_false(archive.insert(genome, MAPElitesEvaluation(-4, [0.5])))
    assert_true(archive.insert(genome, MAPElitesEvaluation(-2, [0.5])))
    assert_equal(archive.elite_ref(0).genome[0], 99)
    assert_equal(archive.size(), 1)
    assert_equal(archive.coverage(), 0.5)
    var snapshot = archive.elite(0)
    snapshot.genome[0] = 7
    snapshot.descriptor[0] = 1
    var duplicate = archive.copy()
    assert_true(duplicate.insert([8], MAPElitesEvaluation(10, [0.0])))
    assert_equal(archive.elite(0).genome[0], 99)
    assert_equal(archive.elite(0).descriptor[0], 0.5)
    assert_false(archive.insert(genome, MAPElitesEvaluation(999, [2.1])))
    with assert_raises():
        _ = archive.insert(genome, MAPElitesEvaluation(nan[.float64](), [0.0]))
    with assert_raises():
        _ = archive.insert(genome, MAPElitesEvaluation(inf[.float64](), [0.0]))
    with assert_raises():
        _ = archive.insert(genome, MAPElitesEvaluation(4, []))
    assert_equal(archive.elite(0).fitness, -2)
    assert_true(archive.insert([4], MAPElitesEvaluation(-100, [2.0])))
    assert_equal(archive.coverage(), 1)
    var cells = archive.occupied_cells()
    assert_equal(cells[0], 0)
    assert_equal(cells[1], 1)
    var seen = List[Int](length=2, fill=0)
    for seed in range(200):
        var a = archive.sample(UInt64(seed))
        var b = archive.sample(UInt64(seed))
        ref borrowed = archive.sample_ref(UInt64(seed))
        assert_equal(a.cell, b.cell)
        assert_equal(borrowed.cell, a.cell)
        assert_equal(borrowed.genome[0], a.genome[0])
        assert_equal(a.fitness, b.fitness)
        seen[a.cell] += 1
    assert_true(seen[0] > 0 and seen[1] > 0)


def test_archive_independent_model() raises:
    # Independent oracle scans the full history and tests explicit intervals.
    var grid = MAPElitesGrid([0.0, 0.0], [4.0, 3.0], [4, 3])
    var high = MAPElitesArchive[Int](grid)
    var low = MAPElitesArchive[Int](grid, maximize=False)
    var xs = List[Int]()
    var ys = List[Int]()
    var scores = List[Int]()
    for step in range(180):
        var x = (step * 17 + step // 7) % 6 - 1
        var y = (step * 11 + step // 5) % 5 - 1
        var score = (step * 13) % 23 - 11
        xs.append(x)
        ys.append(y)
        scores.append(score)
        var evaluation = MAPElitesEvaluation(
            Float64(score), [Float64(x) + 0.25, Float64(y) + 0.25]
        )
        _ = high.insert(step, evaluation)
        _ = low.insert(step, evaluation)
        var occupied = 0
        for bx in range(4):
            for by in range(3):
                var best = -1
                var worst = -1
                for i in range(len(xs)):
                    if xs[i] == bx and ys[i] == by:
                        if best < 0 or scores[i] > scores[best]:
                            best = i
                        if worst < 0 or scores[i] < scores[worst]:
                            worst = i
                var cell = bx * 3 + by
                assert_equal(high.contains(cell), best >= 0)
                assert_equal(low.contains(cell), worst >= 0)
                if best >= 0:
                    occupied += 1
                    assert_equal(high.elite(cell).genome, best)
                    assert_equal(low.elite(cell).genome, worst)
                    assert_equal(
                        high.elite(cell).fitness, Float64(scores[best])
                    )
        assert_equal(high.size(), occupied)


struct CountingProblem(MAPElitesProblem):
    comptime Genome = Int
    var calls: Int
    var mutations: Int
    var bad: Bool

    def __init__(out self, bad: Bool = False):
        self.calls = 0
        self.mutations = 0
        self.bad = bad

    def evaluate(mut self, candidate: Int) raises -> MAPElitesEvaluation:
        self.calls += 1
        if self.bad:
            raise Error("evaluation failed")
        return MAPElitesEvaluation(Float64(candidate), [Float64(candidate)])

    def mutate(mut self, parent: Int, seed: UInt64) raises -> Int:
        self.mutations += 1
        return parent + 1 + Int(seed % 2)


def test_solver_budgets_and_replay() raises:
    var grid = MAPElitesGrid([0.0], [10.0], [5])
    var seeds: List[Int] = [0, 2]
    var a = CountingProblem()
    var b = CountingProblem()
    var first = map_elites(a, grid, seeds, seed=42, max_evaluations=71)
    var second = map_elites(b, grid, seeds, seed=42, max_evaluations=71)
    assert_equal(first.evaluations, 71)
    assert_equal(a.calls, 71)
    assert_equal(a.mutations, 69)
    assert_equal(first.accepted, second.accepted)
    assert_equal(seeds[0], 0)
    for cell in first.archive.occupied_cells():
        assert_equal(
            first.archive.elite(cell).genome, second.archive.elite(cell).genome
        )
    var empty = CountingProblem()
    var zero = map_elites(empty, grid, List[Int](), seed=0, max_evaluations=0)
    assert_equal(zero.archive.size(), 0)
    assert_equal(empty.calls, 0)
    with assert_raises():
        _ = map_elites(empty, grid, seeds, seed=0, max_evaluations=1)
    with assert_raises():
        _ = map_elites(empty, grid, List[Int](), seed=0, max_evaluations=-1)
    with assert_raises():
        _ = map_elites(empty, grid, List[Int](), seed=0, max_evaluations=1)
    assert_equal(empty.calls, 0)
    var outside = map_elites(empty, grid, [-1], seed=0, max_evaluations=1)
    assert_equal(outside.archive.size(), 0)
    with assert_raises():
        _ = map_elites(empty, grid, [-1], seed=0, max_evaluations=2)
    var bad = CountingProblem(True)
    with assert_raises():
        _ = map_elites(bad, grid, seeds, seed=0, max_evaluations=2)
    assert_equal(bad.calls, 1)
    var minimal = CountingProblem()
    var result = map_elites(
        minimal, grid, [1, 0, 1], seed=0, max_evaluations=3, maximize=False
    )
    assert_equal(result.archive.elite(0).genome, 0)
    assert_equal(result.accepted, 2)
    assert_equal(minimal.mutations, 0)


struct BrainProblem(MAPElitesProblem):
    comptime Genome = NEATGenome
    var history: NEATInnovationTracker

    def __init__(out self) raises:
        self.history = NEATInnovationTracker(1, 1)

    def evaluate(mut self, genome: NEATGenome) raises -> MAPElitesEvaluation:
        var left = genome.activate([-1.0], 4)[0]
        var right = genome.activate([1.0], 4)[0]
        return MAPElitesEvaluation(
            -((left + 1) ** 2 + (right - 1) ** 2), [left, right]
        )

    def mutate(mut self, parent: NEATGenome, seed: UInt64) raises -> NEATGenome:
        var child = parent.copy()
        child.mutate_weights(seed, 0.4)
        var genes = child.connections()
        if len(genes) > 0:
            _ = self.history.split_connection(
                child, genes[Int(seed % UInt64(len(genes)))].innovation
            )
        return child^


def test_neat_integration() raises:
    var grid = MAPElitesGrid([-1.0, -1.0], [1.0, 1.0], [4, 4])
    var problem = BrainProblem()
    var replay = BrainProblem()
    var seeds = List[NEATGenome]()
    var seeds2 = List[NEATGenome]()
    for i in range(-2, 3):
        var genome = problem.history.minimal()
        var other = replay.history.minimal()
        _ = problem.history.add_connection(genome, 0, 2, Float64(i))
        _ = replay.history.add_connection(other, 0, 2, Float64(i))
        seeds.append(genome^)
        seeds2.append(other^)
    var result = map_elites(problem, grid, seeds, seed=123, max_evaluations=40)
    var again = map_elites(replay, grid, seeds2, seed=123, max_evaluations=40)
    assert_equal(result.evaluations, 40)
    assert_equal(result.accepted, again.accepted)
    assert_true(result.archive.size() >= 3)
    assert_equal(len(seeds[0].nodes()), 3)
    assert_equal(seeds[0].connections()[0].weight, -2)
    for cell in result.archive.occupied_cells():
        var elite = result.archive.elite(cell)
        var evaluation = problem.evaluate(elite.genome)
        assert_equal(evaluation.fitness, elite.fitness)
        assert_equal(grid.cell_index(evaluation.descriptor), cell)
        assert_equal(elite.fitness, again.archive.elite(cell).fitness)
        var expected = again.archive.elite(cell).genome.connections()
        var actual = elite.genome.connections()
        assert_equal(len(actual), len(expected))
        for i in range(len(actual)):
            assert_equal(actual[i].innovation, expected[i].innovation)
            assert_equal(actual[i].weight, expected[i].weight)
            assert_equal(actual[i].enabled, expected[i].enabled)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
