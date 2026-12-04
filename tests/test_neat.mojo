from std.collections import Span
from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from std.math import tanh, inf, nan
from datastructures.neat import (
    NEATGenome,
    NEATInnovationTracker,
    neat_crossover,
    neat_distance,
    neat_species,
)


def test_history_and_mutations() raises:
    var history = NEATInnovationTracker(1, 1)
    var a = history.minimal()
    var b = history.minimal()
    assert_true(history.add_connection(a, 0, 2, 2))
    assert_true(history.add_connection(b, 0, 2, 3))
    assert_false(history.add_connection(a, 0, 2, 99))
    assert_equal(a.connections()[0].weight, 2)
    assert_equal(a.connections()[0].innovation, b.connections()[0].innovation)
    assert_true(history.split_connection(a, 0))
    assert_true(history.split_connection(b, 0))
    assert_false(history.split_connection(a, 0))
    assert_equal(len(a.nodes()), 4)
    for i in range(3):
        assert_equal(
            a.connections()[i].innovation, b.connections()[i].innovation
        )
        assert_equal(a.connections()[i].source, b.connections()[i].source)
        assert_equal(a.connections()[i].target, b.connections()[i].target)
    assert_false(a.connections()[0].enabled)
    assert_equal(a.connections()[1].weight, 1)
    assert_equal(a.connections()[2].weight, 2)
    assert_true(history.add_connection(a, 0, 2, 4))
    assert_false(history.split_connection(a, 0))
    var snapshot = a.connections()
    snapshot[0].weight = 123
    assert_equal(a.connections()[0].weight, 4)
    var copy = a.copy()
    copy.set_weight(0, 5)
    assert_equal(a.connections()[0].weight, 4)
    a.mutate_weights(123, 0)
    assert_equal(a.connections()[0].weight, 4)
    var replay = a.copy()
    a.mutate_weights(42, 0.2)
    replay.mutate_weights(42, 0.2)
    for i in range(3):
        assert_equal(a.connections()[i].weight, replay.connections()[i].weight)


def test_execution_model() raises:
    # Independent dense synchronous recurrence, with bias and output self-loop.
    var history = NEATInnovationTracker(2, 1)
    var genome = history.minimal()
    assert_equal(genome.activate([2.0, 3.0])[0], 0)
    assert_equal(len(genome.connections_view()), 0)
    assert_equal(len(genome.nodes_view()), 4)
    _ = history.add_connection(genome, 0, 3, 0.5)
    _ = history.add_connection(genome, 1, 3, -0.25)
    _ = history.add_connection(genome, 2, 3, 0.1)
    _ = history.add_connection(genome, 3, 3, 0.75)
    var nodes = genome.nodes_view()
    var genes = genome.connections_view()
    assert_equal(nodes[3], 3)
    assert_equal(genes[3].source, 3)
    assert_equal(genes[3].weight, 0.75)
    var padded: Array[Float64, 3] = [99.0, 2.0, 3.0]
    var input_view = Span(padded).as_imm()[1:3]
    var expected: Float64 = 0
    for ticks in range(1, 20):
        expected = tanh(2.0 * 0.5 + 3.0 * -0.25 + 0.1 + expected * 0.75)
        assert_true(
            abs(genome.activate(input_view, ticks)[0] - expected) < 1e-14
        )
    _ = history.split_connection(genome, 0)
    assert_false(genome.connections_view()[0].enabled)
    # Hidden node sees input on tick 1, output sees hidden on tick 2.
    var output: Float64 = 0
    var hidden: Float64 = 0
    for ticks in range(1, 12):
        output = tanh(3.0 * -0.25 + 0.1 + output * 0.75 + hidden * 0.5)
        hidden = tanh(2.0)
        assert_true(abs(genome.activate([2.0, 3.0], ticks)[0] - output) < 1e-14)
    var bias_history = NEATInnovationTracker(0, 1)
    var bias = bias_history.minimal()
    _ = bias_history.add_connection(bias, 0, 1, 2)
    assert_equal(bias.activate(List[Float64]())[0], tanh(Float64(2)))


def test_crossover_and_species() raises:
    var history = NEATInnovationTracker(1, 1)
    var a = history.minimal()
    var b = history.minimal()
    _ = history.add_connection(a, 0, 2, 2)
    _ = history.add_connection(b, 0, 2, 4)
    _ = history.add_connection(a, 1, 2, 1)
    _ = history.split_connection(b, 0)
    assert_equal(neat_distance(a, b, excess=1, disjoint=2, weight=0.5), 5)
    assert_equal(neat_distance(a, b), neat_distance(b, a))
    assert_equal(neat_distance(a, a), 0)
    var saw_a = False
    var saw_b = False
    var saw_enabled = False
    var saw_disabled = False
    for seed in range(100):
        var child = neat_crossover(a, b, seed=UInt64(seed))
        var replay = neat_crossover(a, b, seed=UInt64(seed))
        assert_equal(len(child.connections()), 2)
        assert_equal(len(child.nodes()), 3)
        for i in range(2):
            assert_equal(
                child.connections()[i].weight, replay.connections()[i].weight
            )
            assert_equal(
                child.connections()[i].enabled, replay.connections()[i].enabled
            )
        var first = child.connections()[0].copy()
        saw_a = saw_a or first.weight == 2
        saw_b = saw_b or first.weight == 4
        saw_enabled = saw_enabled or first.enabled
        saw_disabled = saw_disabled or not first.enabled
        var equal_child = neat_crossover(
            a, b, seed=UInt64(seed), equal_fitness=True
        )
        assert_equal(len(equal_child.connections()), 4)
        assert_equal(len(equal_child.nodes()), 4)
        _ = equal_child.activate([0.5], 3)
    assert_true(saw_a and saw_b and saw_enabled and saw_disabled)
    var population = List[NEATGenome]()
    population.append(a.copy())
    population.append(b.copy())
    population.append(a.copy())
    var groups = neat_species(population, 0.1)
    assert_equal(groups[0], 0)
    assert_equal(groups[1], 1)
    assert_equal(groups[2], 0)
    groups = neat_species(population, 0)
    assert_equal(groups[2], 2)
    assert_equal(len(neat_species(List[NEATGenome](), 1)), 0)
    var empty = history.minimal()
    assert_equal(neat_distance(empty, empty), 0)
    assert_equal(neat_distance(empty, a), 2)
    assert_equal(len(neat_crossover(empty, a, seed=0).connections()), 0)


def test_invalid_dimensions_and_endpoints() raises:
    with assert_raises():
        _ = NEATInnovationTracker(-1, 1)
    with assert_raises():
        _ = NEATInnovationTracker(1, 0)
    var history = NEATInnovationTracker(1, 1)
    var genome = history.minimal()
    with assert_raises():
        _ = history.add_connection(genome, 0, 0, 1)
    with assert_raises():
        _ = history.add_connection(genome, 0, 1, 1)
    with assert_raises():
        _ = history.add_connection(genome, -1, 2, 1)
    with assert_raises():
        _ = history.add_connection(genome, 0, 99, 1)
    with assert_raises():
        _ = history.add_connection(genome, 0, 2, nan[.float64]())
    with assert_raises():
        _ = history.split_connection(genome, 0)
    assert_equal(len(genome.connections()), 0)


def test_invalid_execution_and_weights() raises:
    var history = NEATInnovationTracker(1, 1)
    var genome = history.minimal()
    with assert_raises():
        _ = genome.activate([1.0], 0)
    with assert_raises():
        _ = genome.activate(List[Float64]())
    with assert_raises():
        _ = genome.activate([inf[.float64]()])
    with assert_raises():
        genome.mutate_weights(0, -1)
    with assert_raises():
        genome.set_weight(99, 1)


def test_invalid_comparisons_and_overflow() raises:
    var history = NEATInnovationTracker(1, 1)
    var genome = history.minimal()
    with assert_raises():
        _ = neat_distance(genome, genome, weight=-1)
    with assert_raises():
        _ = neat_species(List[NEATGenome](), inf[.float64]())
    var other_history = NEATInnovationTracker(2, 1)
    var other = other_history.minimal()
    with assert_raises():
        _ = neat_crossover(genome, other, seed=1)
    _ = history.add_connection(genome, 0, 2, 1.7e308)
    with assert_raises():
        _ = genome.activate([2.0])
    with assert_raises():
        genome.set_weight(0, inf[.float64]())
    assert_equal(genome.connections()[0].weight, 1.7e308)


def test_distance_model_and_long_trace() raises:
    var history = NEATInnovationTracker(2, 2)
    var a = history.minimal()
    var b = history.minimal()
    var state = UInt64(123)
    for step in range(60):
        state = state * 6364136223846793005 + 1442695040888963407
        var nodes = a.nodes()
        var source = nodes[Int(state % UInt64(len(nodes)))]
        var target = 3 + Int((state >> 32) % 2)
        _ = history.add_connection(a, source, target, Float64(step) * 0.1)
        if step % 3 == 0:
            var genes = a.connections()
            _ = history.split_connection(
                a, genes[Int(state % UInt64(len(genes)))].innovation
            )
        if step % 4 == 0:
            b = neat_crossover(b, a, seed=state, equal_fitness=True)
            b.mutate_weights(state, 0.25)
        var left = a.connections()
        var right = b.connections()
        var excess = 0
        var disjoint = 0
        var matches = 0
        var difference: Float64 = 0
        var max_left = -1
        var max_right = -1
        for gene in left:
            max_left = max(max_left, gene.innovation)
        for gene in right:
            max_right = max(max_right, gene.innovation)
        for gene in left:
            var found = False
            for other in right:
                if gene.innovation == other.innovation:
                    found = True
                    matches += 1
                    difference += abs(gene.weight - other.weight)
            if not found:
                excess += Int(gene.innovation > max_right)
                disjoint += Int(gene.innovation <= max_right)
        for gene in right:
            var found = False
            for other in left:
                found = found or gene.innovation == other.innovation
            if not found:
                excess += Int(gene.innovation > max_left)
                disjoint += Int(gene.innovation <= max_left)
        var n = max(len(left), len(right))
        if n < 20:
            n = 1
        var expected = Float64(excess) / Float64(n) + Float64(
            disjoint
        ) / Float64(n)
        if matches > 0:
            expected += 0.4 * difference / Float64(matches)
        assert_true(abs(neat_distance(a, b) - expected) < 1e-12)
        assert_true(abs(neat_distance(b, a) - expected) < 1e-12)
        for i in range(1, len(left)):
            assert_true(left[i - 1].innovation < left[i].innovation)
        _ = a.activate([0.1, -0.2], 4)
        _ = b.activate([0.1, -0.2], 4)
    assert_true(len(a.connections()) >= 20)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
