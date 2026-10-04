from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.math import inf, nan
from datastructures.nsga_iii import nsga_iii, nsga_iii_select, _normalize
from datastructures.nsga_ii import NSGAProblem


def test_geometry() raises:
    # Analytic simplex intercepts are 2, 4, 8. Each axis normalizes to unity.
    var scores: List[List[Float64]] = [
        [2.0, 0.0, 0.0],
        [0.0, 4.0, 0.0],
        [0.0, 0.0, 8.0],
        [0.5, 1.0, 2.0],
    ]
    var normalized = _normalize(scores)
    for i in range(3):
        for j in range(3):
            assert_true(
                abs(normalized[i][j] - (Float64(1) if i == j else Float64(0)))
                < 1e-10
            )
    for j in range(3):
        assert_true(abs(normalized[3][j] - 0.25) < 1e-10)
    var refs: List[List[Float64]] = [
        [1.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        [0.0, 0.0, 1.0],
    ]
    for seed in range(20):
        var selected = nsga_iii_select(scores, refs, count=3, seed=UInt64(seed))
        var seen = List[Bool](length=4, fill=False)
        for i in selected:
            seen[i] = True
        for i in range(3):
            assert_true(seen[i])
        assert_true(not seen[3])
    # Worse fronts must not perturb the normalization of the selection set.
    var extended = scores.copy()
    extended.append([1e300, 1e300, 1e300])
    for seed in range(10):
        var a = nsga_iii_select(scores, refs, count=3, seed=UInt64(seed))
        var b = nsga_iii_select(extended, refs, count=3, seed=UInt64(seed))
        for i in range(3):
            assert_equal(a[i], b[i])
    var exact = nsga_iii_select(extended, refs, count=4, seed=0)
    for i in range(4):
        assert_equal(exact[i], i)
    # A strictly better complete front must survive. The occupied x niche
    # forces the remaining slot into the y niche, despite x's zero distance.
    var layered: List[List[Float64]] = [[0.0, 0.0], [1.0, 3.0], [3.0, 1.0]]
    var axes: List[List[Float64]] = [[1.0, 0.0], [0.0, 1.0]]
    for seed in range(20):
        var got = nsga_iii_select(layered, axes, count=2, seed=UInt64(seed))
        assert_equal(got[0], 0)
        assert_equal(got[1], 1)


def test_degeneracy() raises:
    var constant: List[List[Float64]] = [
        [7.0, 7.0],
        [7.0, 7.0],
        [7.0, 7.0],
        [7.0, 7.0],
    ]
    var refs: List[List[Float64]] = [
        [1.0, 0.0],
        [0.0, 1.0],
        [1.0, 1.0],
        [1.0, 0.0],
    ]
    var zero = _normalize(constant)
    for row in zero:
        for x in row:
            assert_equal(x, 0.0)
    var extreme: List[List[Float64]] = [
        [-1.7e308, 1.7e308],
        [0.0, 0.0],
        [1.7e308, -1.7e308],
    ]
    var normalized = _normalize(extreme)
    assert_equal(normalized[0][0], 0.0)
    assert_equal(normalized[0][1], 1.0)
    assert_equal(normalized[1][0], 0.5)
    var singular: List[List[Float64]] = [[0.0, 5.0], [1.0, 5.0], [2.0, 5.0]]
    var fallback = _normalize(singular)
    assert_equal(fallback[1][0], 0.5)
    assert_equal(fallback[2][1], 0.0)
    for count in range(5):
        var a = nsga_iii_select(constant, refs, count=count, seed=42)
        var b = nsga_iii_select(constant, refs, count=count, seed=42)
        assert_equal(len(a), count)
        var seen = List[Bool](length=4, fill=False)
        for k in range(count):
            assert_equal(a[k], b[k])
            assert_true(not seen[a[k]])
            seen[a[k]] = True
    var scaled: List[List[Float64]] = [[1.7e308, 0.0], [0.0, 1e-300]]
    var ordinary: List[List[Float64]] = [[1.0, 0.0], [0.0, 1.0]]
    var a = nsga_iii_select(extreme, scaled, count=2, seed=12)
    var b = nsga_iii_select(extreme, ordinary, count=2, seed=12)
    for i in range(2):
        assert_equal(a[i], b[i])


def test_occupied_niche_sampling() raises:
    # Identical objectives associate to the first direction. First admission
    # uses the stable nearest tie; subsequent admissions must vary with seed.
    var scores: List[List[Float64]] = [[0.0], [0.0], [0.0], [0.0]]
    var refs: List[List[Float64]] = [[1.0]]
    var seen = List[Bool](length=4, fill=False)
    for seed in range(32):
        var selected = nsga_iii_select(scores, refs, count=2, seed=UInt64(seed))
        assert_equal(selected[0], 0)
        seen[selected[1]] = True
    for i in range(1, 4):
        assert_true(seen[i])


def test_front_model() raises:
    # Independent repeated removal constructs ranks; every retained lower
    # front must be complete. Cover ties, negative values, 1..5 objectives.
    var state = UInt64(72)
    for sample in range(100):
        var n = sample % 17
        var m = sample % 5 + 1
        var scores = List[List[Float64]]()
        var refs = List[List[Float64]]()
        for j in range(m):
            var axis = List[Float64](length=m, fill=0)
            axis[j] = 1
            refs.append(axis^)
        for _ in range(n):
            var row = List[Float64]()
            for _ in range(m):
                state = state * 6364136223846793005 + 1
                row.append(Float64(Int(state % 11) - 5))
            scores.append(row^)
        var ranks = List[Int](length=n, fill=-1)
        var remaining = n
        var rank = 0
        while remaining > 0:
            var front = List[Int]()
            for i in range(n):
                if ranks[i] >= 0:
                    continue
                var dominated = False
                for j in range(n):
                    if ranks[j] >= 0:
                        continue
                    var better = False
                    var worse = False
                    for k in range(m):
                        better = better or scores[j][k] < scores[i][k]
                        worse = worse or scores[j][k] > scores[i][k]
                    dominated = dominated or (better and not worse)
                if not dominated:
                    front.append(i)
            for i in front:
                ranks[i] = rank
                remaining -= 1
            rank += 1
        for count in range(n + 1):
            var selected = nsga_iii_select(
                scores, refs, count=count, seed=state
            )
            assert_equal(len(selected), count)
            var seen = List[Bool](length=n, fill=False)
            for i in selected:
                assert_true(not seen[i])
                seen[i] = True
            for i in selected:
                for j in range(n):
                    if ranks[j] < ranks[i]:
                        assert_true(seen[j])


@fieldwise_init
struct Integers(NSGAProblem):
    comptime Genome = Int
    var calls: Int

    def evaluate(mut self, x: Int) raises -> List[Float64]:
        self.calls += 1
        return [
            Float64(x * x),
            Float64((x - 4) * (x - 4)),
            Float64((x + 4) * (x + 4)),
        ]

    def breed(mut self, a: Int, b: Int, seed: UInt64) raises -> Int:
        return max(-6, min(6, (a + b) // 2 + Int(seed % 3) - 1))


def test_solver() raises:
    var initial: List[Int] = [-6, -3, 0, 3, 6]
    var refs: List[List[Float64]] = [
        [1.0, 0.0, 0.0],
        [0.0, 1.0, 0.0],
        [0.0, 0.0, 1.0],
        [1.0, 1.0, 1.0],
    ]
    for budget in range(5, 29):
        var p = Integers(0)
        var q = Integers(0)
        var a = nsga_iii(
            p, initial, refs, objective_count=3, seed=72, max_evaluations=budget
        )
        var b = nsga_iii(
            q, initial, refs, objective_count=3, seed=72, max_evaluations=budget
        )
        assert_equal(a.evaluations, budget)
        assert_equal(p.calls, budget)
        assert_equal(a.generations, (budget - 5 + 4) // 5)
        assert_equal(len(a.population), 5)
        for i in range(5):
            assert_equal(a.population[i], b.population[i])
            var row = p.evaluate(a.population[i])
            for j in range(3):
                assert_equal(a.scores[i][j], row[j])
        assert_equal(initial[0], -6)
        assert_equal(refs[0][0], 1.0)


@fieldwise_init
struct Owned(NSGAProblem):
    comptime Genome = List[Int]
    var mode: Int

    def evaluate(mut self, x: List[Int]) raises -> List[Float64]:
        if self.mode == 1:
            raise Error("evaluation failed")
        if self.mode == 2:
            return [nan[.float64]()]
        if self.mode == 3:
            return [0.0, 1.0]
        return [Float64(x[0])]

    def breed(
        mut self, a: List[Int], b: List[Int], seed: UInt64
    ) raises -> List[Int]:
        if self.mode == 4:
            raise Error("breeding failed")
        return [min(a[0], b[0]) - 1]


def test_owned_and_errors() raises:
    var initial: List[List[Int]] = [[2], [3]]
    var refs: List[List[Float64]] = [[1.0]]
    var problem = Owned(0)
    var result = nsga_iii(
        problem, initial, refs, objective_count=1, seed=4, max_evaluations=7
    )
    var copied = result.copy()
    result.population[0][0] = 500
    assert_true(copied.population[0][0] != 500)
    assert_equal(initial[0][0], 2)
    for mode in range(1, 5):
        var broken = Owned(mode)
        with assert_raises():
            _ = nsga_iii(
                broken,
                initial,
                refs,
                objective_count=1,
                seed=4,
                max_evaluations=3,
            )
    var integers = Integers(0)
    var genomes: List[Int] = [1, 2]
    with assert_raises():
        _ = nsga_iii(
            integers,
            genomes,
            refs,
            objective_count=3,
            seed=0,
            max_evaluations=2,
        )
    with assert_raises():
        _ = nsga_iii(
            integers,
            genomes,
            refs,
            objective_count=1,
            seed=0,
            max_evaluations=1,
        )
    assert_equal(integers.calls, 0)
    var empty = List[List[Float64]]()
    var selected = nsga_iii_select(empty, refs, count=0, seed=0)
    assert_equal(len(selected), 0)
    var bad_refs: List[List[Float64]] = [
        [0.0],
        [-1.0],
        [inf[.float64]()],
        [nan[.float64]()],
    ]
    for row in bad_refs:
        var bad = List[List[Float64]]()
        bad.append(row.copy())
        with assert_raises():
            _ = nsga_iii_select(empty, bad, count=0, seed=0)
    with assert_raises():
        _ = nsga_iii_select(empty, empty, count=0, seed=0)
    with assert_raises():
        _ = nsga_iii_select(empty, refs, count=1, seed=0)
    with assert_raises():
        _ = nsga_iii_select(empty, refs, count=-1, seed=0)
    var malformed: List[List[Float64]] = [[1.0], [1.0, 2.0]]
    with assert_raises():
        _ = nsga_iii_select(malformed, refs, count=0, seed=0)
    var bad_scores: List[List[Float64]] = [[inf[.float64]()]]
    with assert_raises():
        _ = nsga_iii_select(bad_scores, refs, count=0, seed=0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
