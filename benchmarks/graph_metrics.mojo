"""Graph results with independent work per timed call and reused inputs."""

from std.benchmark import black_box, keep
from std.testing import assert_equal
from std.time import perf_counter_ns
from datastructures import (
    CSRGraph,
    SimpleUndirectedGraph,
    UndirectedEdge,
    WeightedEdge,
    degree_centrality,
    sloan_ordering,
    edge_coloring,
    minimum_mean_cycle,
    maximum_mean_cycle,
)
from value_timing import header


def _time(
    mode: Int,
    n: Int,
    width: Int,
    sample: Int,
    operation: Some[def() raises -> Int],
) raises:
    var reps = max(2, 8192 // (n * (n if mode >= 7 else 1)))
    var checksum = 0
    var started = perf_counter_ns()
    for _ in range(reps):
        var value = operation()
        keep(value)
        checksum += value
    var elapsed = perf_counter_ns() - started
    keep(checksum)
    if sample >= 0:
        print(
            mode,
            n,
            width,
            sample,
            reps,
            Float64(elapsed) / Float64(reps),
            checksum,
            sep=",",
        )


def _degrees(n: Int) raises:
    var arcs = List[Tuple[Int, Int]]()
    for u in range(n):
        for v in [
            u,
            (u + 1) % n,
            (u + n - 1) % n,
            (u + 1) % n,
            (37 * u + 11) % n,
        ]:
            arcs.append((u, v))
    var g = CSRGraph(n, arcs)

    def degrees() raises {g, n} -> Int:
        var d = degree_centrality(black_box(g))
        keep(d)
        return (
            d.in_degree[0] + 3 * d.out_degree[n // 2] + 5 * d.in_degree[n - 1]
        )

    for sample in range(-2, 7):
        _time(0, n, 1, sample, degrees)


def _simple(n: Int, mode: Int) raises:
    comptime E = UndirectedEdge
    var edges = List[E]()
    if mode == 1:
        for i in range(1, n):
            edges.append(E(i - 1, i))
    elif mode == 2:
        for i in range(n - 1, 0, -1):
            edges.append(E(0, i))
    else:
        for i in range(n):
            for j in range(i + 1, min(n, i + 12)):
                if j == i + 1 or (i + j) % 3:
                    edges.append(E(i, j))
    var g = SimpleUndirectedGraph(n, edges)
    var endpoints: List[Tuple[Int, Int]] = [(0, n - 1)]
    var expected = sloan_ordering(g, endpoints)
    comptime for w in [2, 4, 8, 16]:
        assert_equal(sloan_ordering[w](g, endpoints).order, expected.order)
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def order() raises {g, endpoints, n} -> Int:
                        var p = sloan_ordering[w](black_box(g), endpoints)
                        keep(p)
                        return (
                            p.order[1]
                            + 3 * p.order[n // 2]
                            + 5 * p.inverse[n - 1]
                        )

                    _time(mode, n, w, sample, order)

        def colors() raises {g} -> Int:
            var a = edge_coloring(black_box(g))
            keep(a)
            return (
                a.color_count
                + 3 * a.colors[0]
                + 5 * a.colors[len(a.colors) // 2]
            )

        _time(3 + mode, n, 1, sample, colors)


def _cycles(n: Int) raises:
    var arcs = List[WeightedEdge]()
    for u in range(n):
        for j in range(3):
            var to = (u + 1 + j * j) % n
            arcs.append(WeightedEdge(u, to, Int64((37 * u + 11 * j) % 47 - 23)))
    arcs.append(WeightedEdge(n - 1, n - 1, -47))
    arcs.append(WeightedEdge(0, 0, 47))

    def low() raises {n, arcs} -> Int:
        var result = minimum_mean_cycle(n, black_box(arcs))
        keep(result)
        return result.value().edge_indices[0] + Int(result.value().total_weight)

    def high() raises {n, arcs} -> Int:
        var result = maximum_mean_cycle(n, black_box(arcs))
        keep(result)
        return result.value().edge_indices[0] + Int(result.value().total_weight)

    assert_equal(low(), 3 * n - 47)
    assert_equal(high(), 3 * n + 1 + 47)
    for sample in range(-2, 7):
        _time(7, n, 1, sample, low)
        _time(8, n, 1, sample, high)


def _ring(n: Int) raises:
    # Periodic shortest-walk rows exercise the complete mean-cycle search.
    var arcs = List[WeightedEdge]()
    var expected = 0
    for u in range(n):
        var c = (37 * u + 11) % 47 - 23
        var v = (u + 1) % n
        arcs.append(WeightedEdge(u, v, Int64(c - 1)))
        arcs.append(WeightedEdge(u, v, Int64(c + 1)))
        expected += c - 1

    def ring() raises {n, arcs} -> Int:
        var result = minimum_mean_cycle(n, black_box(arcs))
        keep(result)
        return len(result.value().edge_indices) + 3 * Int(
            result.value().total_weight
        )

    assert_equal(ring(), n + 3 * expected)
    for sample in range(-2, 7):
        _time(9, n, 1, sample, ring)


def main() raises:
    header()
    for n in [127, 1027, 8191]:
        _degrees(n)
    for n in [31, 127, 509]:
        for mode in range(1, 4):
            _simple(n, mode)
    for n in [17, 67, 257]:
        _cycles(n)
        _ring(n)
