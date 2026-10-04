"""SCC reachability and 2-SAT exhaustive truth-table models."""
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import (
    AdjacencyListGraph,
    strongly_connected_components,
    TwoSAT,
)


def check_scc(graph: AdjacencyListGraph, mut reach: List[Bool]) raises:
    var n = graph.vertex_count()
    for i in range(n):
        reach[i * n + i] = True
    for k in range(n):
        for i in range(n):
            for j in range(n):
                reach[i * n + j] = reach[i * n + j] or (
                    reach[i * n + k] and reach[k * n + j]
                )
    var result = strongly_connected_components(graph)
    var packed = strongly_connected_components(graph.to_csr())
    assert_equal(result.component_ids, packed.component_ids)
    assert_equal(result.components, packed.components)
    var count = len(result.components)
    assert_equal(result.condensation.vertex_count(), count)
    var visited = List[Bool](length=n, fill=False)
    for component in range(count):
        assert_true(len(result.components[component]) > 0)
        for vertex in result.components[component]:
            assert_false(visited[vertex])
            visited[vertex] = True
            assert_equal(result.component_ids[vertex], component)
    for i in range(n):
        assert_true(visited[i])
        for j in range(n):
            assert_equal(
                result.component_ids[i] == result.component_ids[j],
                reach[i * n + j] and reach[j * n + i],
            )
    var expected = List[Bool](length=count * count, fill=False)
    for source in range(n):
        for destination in graph.neighbors(source):
            var a = result.component_ids[source]
            var b = result.component_ids[destination]
            if a != b:
                assert_true(a < b)
                expected[a * count + b] = True
    var actual = List[Bool](length=count * count, fill=False)
    for source in range(count):
        assert_equal(
            result.condensation.out_degree(source),
            packed.condensation.out_degree(source),
        )
        for edge in range(result.condensation.out_degree(source)):
            var destination = result.condensation.neighbor_at(source, edge)
            assert_equal(
                destination, packed.condensation.neighbor_at(source, edge)
            )
            assert_false(actual[source * count + destination])
            actual[source * count + destination] = True
    assert_equal(actual, expected)


def test_exhaustive_scc() raises:
    for n in range(4):
        for mask in range(1 << (n * n)):
            var graph = AdjacencyListGraph(n)
            var reach = List[Bool](length=n * n, fill=False)
            for edge in range(n * n):
                if mask & (1 << edge):
                    graph.add_edge(edge // n, edge % n)
                    reach[edge] = True
            check_scc(graph, reach)


def test_seeded_multigraphs() raises:
    var state = UInt64(20261004)
    for trial in range(128):
        var n = 1 + trial % 17
        var graph = AdjacencyListGraph(n)
        var reach = List[Bool](length=n * n, fill=False)
        for _ in range(trial % 71):
            state = state * UInt64(6364136223846793005) + UInt64(
                1442695040888963407
            )
            var a = Int((state >> 32) % UInt64(n))
            var b = Int((state >> 16) % UInt64(n))
            graph.add_edge(a, b)
            graph.add_edge(a, b)
            reach[a * n + b] = True
        check_scc(graph, reach)


def test_deep_graph_and_result_ownership() raises:
    var n = 20000
    var graph = AdjacencyListGraph(n)
    for i in range(n - 1):
        graph.add_edge(i, i + 1)
    var result = strongly_connected_components(graph)
    assert_equal(len(result.components), n)
    assert_equal(result.condensation.edge_count(), n - 1)
    for i in range(n):
        assert_equal(result.component_ids[i], i)
    var saved = result.copy()
    result.component_ids[0] = -1
    result.components[0][0] = -1
    result.condensation.add_edge(0, n - 1)
    assert_equal(saved.component_ids[0], 0)
    assert_equal(saved.components[0][0], 0)
    assert_equal(saved.condensation.edge_count(), n - 1)
    graph.add_edge(n - 1, 0)
    var cycle = strongly_connected_components(graph.to_csr())
    assert_equal(len(cycle.components), 1)
    assert_equal(cycle.condensation.edge_count(), 0)
    assert_equal(len(saved.components), n)


@fieldwise_init
struct Clause(Copyable, Movable):
    var first: Int
    var second: Int


def literal_value(literal: Int, mask: Int) -> Bool:
    var index = literal - 1 if literal > 0 else -literal - 1
    var value = Bool(mask & (1 << index))
    return value if literal > 0 else not value


def check_formula(formula: TwoSAT, clauses: List[Clause]) raises:
    var n = formula.variable_count()
    assert_equal(formula.clause_count(), len(clauses))
    var possible = False
    for mask in range(1 << n):
        var valid = True
        for clause in clauses:
            valid = valid and (
                literal_value(clause.first, mask)
                or literal_value(clause.second, mask)
            )
        possible = possible or valid
    var solution = formula.solve()
    assert_equal(Bool(solution), possible)
    if solution:
        assert_equal(len(solution.value()), n)
        var mask = 0
        for i in range(n):
            if solution.value()[i]:
                mask |= 1 << i
        for clause in clauses:
            assert_true(
                literal_value(clause.first, mask)
                or literal_value(clause.second, mask)
            )
        assert_equal(formula.solve().value(), solution.value())


def test_exhaustive_two_variable_formulas() raises:
    # All subsets of the ten unordered clauses over four signed literals.
    var literals = [1, -1, 2, -2]
    var universe = List[Clause]()
    for a in range(4):
        for b in range(a, 4):
            universe.append(Clause(literals[a], literals[b]))
    for mask in range(1 << len(universe)):
        var formula = TwoSAT(2)
        var clauses = List[Clause]()
        for i in range(len(universe)):
            if mask & (1 << i):
                var clause = universe[i].copy()
                formula.add_clause(clause.first, clause.second)
                clauses.append(clause^)
        check_formula(formula, clauses)


def test_seeded_clause_sequences() raises:
    var state = UInt64(20261004)
    for trial in range(64):
        var n = 1 + trial % 7
        var formula = TwoSAT(n)
        var clauses = List[Clause]()
        check_formula(formula, clauses)
        for _ in range(24):
            state = state * UInt64(6364136223846793005) + UInt64(
                1442695040888963407
            )
            var a = 1 + Int((state >> 32) % UInt64(n))
            var b = 1 + Int((state >> 16) % UInt64(n))
            if state & 1:
                a = -a
            if state & 2:
                b = -b
            formula.add_clause(a, b)
            clauses.append(Clause(a, b))
            check_formula(formula, clauses)


def test_sat_boundaries_ownership_and_invalid_inputs() raises:
    var empty = TwoSAT()
    check_formula(empty, List[Clause]())
    for invalid in [-1, Int.MIN, Int.MAX]:
        with assert_raises():
            _ = TwoSAT(invalid)
    for n in [0, 1, 3]:
        var formula = TwoSAT(n)
        for invalid in [0, n + 1, -n - 1, Int.MIN, Int.MAX]:
            with assert_raises():
                formula.add_clause(invalid, 1)
            with assert_raises():
                formula.add_clause(1, invalid)
            assert_equal(formula.clause_count(), 0)
    var formula = TwoSAT(1)
    formula.add_clause(1, 1)
    var solution = formula.solve()
    assert_true(solution.value()[0])
    var copy = formula.copy()
    formula.add_clause(-1, -1)
    assert_false(Bool(formula.solve()))
    assert_true(copy.solve().value()[0])
    solution.value()[0] = False
    assert_true(copy.solve().value()[0])
    var moved = copy^
    assert_equal(moved.clause_count(), 1)


def test_long_implication_chain() raises:
    var n = 20000
    var formula = TwoSAT(n)
    formula.add_clause(1, 1)
    for i in range(1, n):
        formula.add_clause(-i, i + 1)
    var solution = formula.solve()
    assert_true(Bool(solution))
    for value in solution.value():
        assert_true(value)
    formula.add_clause(-n, -n)
    assert_false(Bool(formula.solve()))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
