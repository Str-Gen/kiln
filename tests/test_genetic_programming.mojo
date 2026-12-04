from std.collections import Span
from std.testing import assert_equal, assert_true, assert_raises, TestSuite
from std.math import isfinite
from std.memory import bitcast
from datastructures import (
    GPNode,
    ExpressionTree,
    GPObjective,
    genetic_programming,
)
from datastructures.differential_evolution import _DERandom


def model(nodes: List[GPNode], mut cursor: Int, x: List[Float64]) -> Float64:
    var node = nodes[cursor]
    cursor += 1
    if node.operation == 0:
        return node.value
    if node.operation == 1:
        return x[node.variable]
    var a = model(nodes, cursor, x)
    var b = model(nodes, cursor, x)
    var result = Float64(1)
    if node.operation == 2:
        result = a + b
    elif node.operation == 3:
        result = a - b
    elif node.operation == 4:
        result = a * b
    elif abs(b) > 1e-12:
        result = a / b
    if not isfinite(result):
        result = 0
    return result


def test_trees() raises:
    var empty = List[Float64]()
    for op in range(2, 6):
        var tokens: List[GPNode] = [GPNode(op), GPNode(0, 6), GPNode(0, 2)]
        var tree = ExpressionTree(tokens)
        var cursor = 0
        assert_equal(tree.evaluate(empty), model(tokens, cursor, empty))
        assert_equal(tree.depth(), 1)
        assert_equal(tree.size(), 3)
    var tokens: List[GPNode] = [
        GPNode(3),
        GPNode(4),
        GPNode(1),
        GPNode(1, variable=1),
        GPNode(0, 2),
    ]
    var tree = ExpressionTree(tokens)
    var x: List[Float64] = [3, 4]
    assert_equal(tree.evaluate(x), 10)
    var branch = tree.subtree(1)
    assert_equal(branch.evaluate(x), 12)
    var replaced = tree.replace_subtree(4, branch)
    assert_equal(replaced.evaluate(x), 0)
    assert_equal(tree.evaluate(x), 10)
    assert_equal(tree.replace_subtree(0, branch).size(), 3)
    var snapshot = tree.nodes()
    snapshot[0] = GPNode(2)
    assert_equal(tree.evaluate(x), 10)
    var denominators: List[Float64] = [0, 1e-12, -1e-12, 2e-12]
    for denominator in denominators:
        var division: List[GPNode] = [
            GPNode(5),
            GPNode(0, 2),
            GPNode(0, denominator),
        ]
        var cursor = 0
        assert_equal(
            ExpressionTree(division).evaluate(empty),
            model(division, cursor, empty),
        )
    var overflow: List[GPNode] = [GPNode(4), GPNode(0, 1e308), GPNode(0, 1e308)]
    assert_equal(ExpressionTree(overflow).evaluate(empty), 0)
    # Deep skewed tree exercises iterative validation/evaluation and edge depth.
    var deep = List[GPNode]()
    for _ in range(2000):
        deep.append(GPNode(2))
        deep.append(GPNode(0, 1))
    deep.append(GPNode(0, 1))
    var tall = ExpressionTree(deep)
    assert_equal(tall.depth(), 2000)
    assert_equal(tall.evaluate(empty), 2001)


def test_borrowed_tree_tokens_and_inputs() raises:
    var tokens: List[GPNode] = [
        GPNode(GPNode.ADD),
        GPNode(GPNode.VARIABLE),
        GPNode(GPNode.CONSTANT, 2),
        GPNode(GPNode.CONSTANT, 99),
    ]
    var tree = ExpressionTree(Span(tokens).as_imm()[0:3])
    tokens[2] = GPNode(GPNode.CONSTANT, 80)
    var view = tree.nodes_view()
    assert_equal(len(view), 3)
    assert_equal(view[2].value, 2)
    var inputs: Array[Float64, 3] = [99.0, 3.0, 80.0]
    assert_equal(tree.evaluate(Span(inputs).as_imm()[1:2]), 5)
    assert_equal(tree.subtree(2).evaluate(Span(inputs).as_imm()[0:0]), 2)
    with assert_raises():
        _ = ExpressionTree(view[0:0])


def test_errors() raises:
    with assert_raises():
        _ = ExpressionTree(List[GPNode]())
    with assert_raises():
        _ = ExpressionTree([GPNode(2), GPNode(0)])
    with assert_raises():
        _ = ExpressionTree([GPNode(0), GPNode(0)])
    with assert_raises():
        _ = ExpressionTree([GPNode(6)])
    with assert_raises():
        _ = ExpressionTree([GPNode(1, variable=-1)])
    with assert_raises():
        _ = ExpressionTree(
            [GPNode(0, bitcast[.float64](UInt64(0x7FF0000000000000)))]
        )
    var variable = ExpressionTree([GPNode(1)])
    with assert_raises():
        _ = variable.evaluate(List[Float64]())
    with assert_raises():
        _ = variable.evaluate([bitcast[.float64](UInt64(0x7FF8000000000000))])
    with assert_raises():
        _ = variable.subtree(-1)
    with assert_raises():
        _ = variable.replace_subtree(1, variable)


@fieldwise_init
struct Recorder(GPObjective):
    var trace: List[ExpressionTree]
    var limit: Int
    var depth_limit: Int

    def evaluate(mut self, candidate: ExpressionTree) raises -> Float64:
        assert_true(candidate.size() <= self.limit)
        assert_true(candidate.depth() <= self.depth_limit)
        var nodes = candidate.nodes()
        var loss = Float64(0)
        for i in range(-3, 4):
            var x: List[Float64] = [Float64(i)]
            var cursor = 0
            var actual = candidate.evaluate(x)
            assert_equal(actual, model(nodes, cursor, x))
            assert_equal(cursor, len(nodes))
            var error = actual - Float64(i * i + i)
            loss += error * error
        self.trace.append(candidate.copy())
        return loss


@fieldwise_init
struct Constant(GPObjective):
    var calls: Int
    var value: Float64

    def evaluate(mut self, candidate: ExpressionTree) raises -> Float64:
        self.calls += 1
        return self.value


def test_solver() raises:
    for seed in range(4):
        var a = Recorder(List[ExpressionTree](), 31, 5)
        var b = Recorder(List[ExpressionTree](), 31, 5)
        var first = genetic_programming(
            a,
            1,
            seed=UInt64(seed),
            max_evaluations=203,
            population_size=12,
            max_nodes=31,
            max_depth=5,
            crossover_probability=1,
            mutation_probability=1,
        )
        var second = genetic_programming(
            b,
            1,
            seed=UInt64(seed),
            max_evaluations=203,
            population_size=12,
            max_nodes=31,
            max_depth=5,
            crossover_probability=1,
            mutation_probability=1,
        )
        assert_equal(first.evaluations, 203)
        assert_equal(first.generations, 17)
        assert_equal(first.termination, "evaluation_budget")
        assert_equal(first.score, second.score)
        var best = bitcast[.float64](UInt64(0x7FF0000000000000))
        for i in range(len(a.trace)):
            var left = a.trace[i].nodes()
            var right = b.trace[i].nodes()
            assert_equal(len(left), len(right))
            for j in range(len(left)):
                assert_equal(left[j].operation, right[j].operation)
                assert_equal(left[j].value, right[j].value)
                assert_equal(left[j].variable, right[j].variable)
            var loss = Float64(0)
            for k in range(-3, 4):
                var x: List[Float64] = [Float64(k)]
                var error = a.trace[i].evaluate(x) - Float64(k * k + k)
                loss += error * error
            best = min(best, loss)
        assert_equal(first.score, best)
    var constant = Constant(0, 7)
    var early = genetic_programming(
        constant,
        0,
        seed=0,
        max_evaluations=20,
        population_size=2,
        target_score=Float64(7),
    )
    assert_equal(early.evaluations, 1)
    assert_equal(early.generations, 0)
    assert_equal(early.termination, "target_reached")
    for budget in range(4, 12):
        var objective = Constant(0, 7)
        var result = genetic_programming(
            objective,
            0,
            seed=1,
            max_evaluations=budget,
            population_size=4,
            max_nodes=1,
            max_depth=0,
            crossover_probability=0,
            mutation_probability=0,
        )
        assert_equal(result.evaluations, budget)
        assert_equal(objective.calls, budget)
        assert_equal(result.generations, (budget - 4) // 3)
        # Independent first-terminal random model: no function/variable draws.
        var rng = _DERandom(1)
        var empty = List[Float64]()
        assert_equal(result.candidate.evaluate(empty), 2 * rng.unit() - 1)


def test_solver_errors() raises:
    var objective = Constant(0, 0)
    with assert_raises():
        _ = genetic_programming(objective, -1, seed=0, max_evaluations=40)
    with assert_raises():
        _ = genetic_programming(objective, 1, seed=0, max_evaluations=39)
    with assert_raises():
        _ = genetic_programming(
            objective, 1, seed=0, max_evaluations=40, max_nodes=0
        )
    with assert_raises():
        _ = genetic_programming(
            objective, 1, seed=0, max_evaluations=40, max_depth=-1
        )
    with assert_raises():
        _ = genetic_programming(
            objective, 1, seed=0, max_evaluations=40, tournament_size=0
        )
    with assert_raises():
        _ = genetic_programming(
            objective,
            1,
            seed=0,
            max_evaluations=40,
            crossover_probability=bitcast[.float64](UInt64(0x7FF8000000000000)),
        )
    with assert_raises():
        _ = genetic_programming(
            objective, 1, seed=0, max_evaluations=40, mutation_probability=1.1
        )
    with assert_raises():
        _ = genetic_programming(
            objective,
            1,
            seed=0,
            max_evaluations=40,
            target_score=bitcast[.float64](UInt64(0x7FF0000000000000)),
        )
    assert_equal(objective.calls, 0)
    var invalid = Constant(0, bitcast[.float64](UInt64(0x7FF8000000000000)))
    with assert_raises():
        _ = genetic_programming(invalid, 0, seed=0, max_evaluations=40)
    assert_equal(invalid.calls, 1)


@fieldwise_init
struct TerminalRecorder(GPObjective):
    var values: List[Float64]

    def evaluate(mut self, candidate: ExpressionTree) raises -> Float64:
        var empty = List[Float64]()
        var value = candidate.evaluate(empty)
        self.values.append(value)
        return value * value


def test_terminal_evolution_model() raises:
    # Independent scalar-array GA model for terminal-only trees. Covers the
    # complete selection/crossover/mutation draw trace and elite placement.
    for seed in range(5):
        var objective = TerminalRecorder(List[Float64]())
        var result = genetic_programming(
            objective,
            0,
            seed=UInt64(seed),
            max_evaluations=37,
            population_size=5,
            max_nodes=1,
            max_depth=0,
            tournament_size=2,
            crossover_probability=0.6,
            mutation_probability=0.4,
        )
        var rng = _DERandom(UInt64(seed))
        var population = List[Float64]()
        var expected = List[Float64]()
        for _ in range(5):
            var value = 2 * rng.unit() - 1
            population.append(value)
            expected.append(value)
        var best = population[0]
        for value in population:
            if value * value < best * best:
                best = value
        while len(expected) < 37:
            var children: List[Float64] = [best]
            for _ in range(4):
                var a = rng.below(5)
                var b = rng.below(5)
                if (
                    population[b] * population[b]
                    < population[a] * population[a]
                ):
                    a = b
                var child = population[a]
                if rng.unit() < 0.6:
                    var donor = rng.below(5)
                    var challenger = rng.below(5)
                    if (
                        population[challenger] * population[challenger]
                        < population[donor] * population[donor]
                    ):
                        donor = challenger
                    _ = rng.below(1)
                    _ = rng.below(1)
                    child = population[donor]
                if rng.unit() < 0.4:
                    _ = rng.below(1)
                    child = 2 * rng.unit() - 1
                children.append(child)
                expected.append(child)
                if child * child < best * best:
                    best = child
            population = children^
        assert_equal(len(objective.values), len(expected))
        for i in range(len(expected)):
            assert_equal(objective.values[i], expected[i])
        assert_equal(result.score, best * best)


@fieldwise_init
struct RaisingObjective(GPObjective):
    def evaluate(mut self, candidate: ExpressionTree) raises -> Float64:
        raise Error("objective failure")


def test_objective_error() raises:
    var objective = RaisingObjective()
    with assert_raises():
        _ = genetic_programming(objective, 0, seed=0, max_evaluations=40)


def test_small_growth_limits() raises:
    for nodes in range(1, 9):
        for depth in range(3):
            var objective = Recorder(List[ExpressionTree](), nodes, depth)
            _ = genetic_programming(
                objective,
                1,
                seed=UInt64(nodes * 7 + depth),
                max_evaluations=25,
                population_size=4,
                max_nodes=nodes,
                max_depth=depth,
                crossover_probability=1,
                mutation_probability=1,
            )
    var objective = Constant(0, 0)
    with assert_raises():
        _ = genetic_programming(
            objective,
            0,
            seed=0,
            max_evaluations=40,
            max_nodes=9223372036854775807,
        )
    with assert_raises():
        _ = genetic_programming(
            objective,
            0,
            seed=0,
            max_evaluations=9223372036854775807,
            population_size=9223372036854775807,
        )
    assert_equal(objective.calls, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
