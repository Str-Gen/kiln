from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    CapacityEdge,
    DimacsFlow,
    read_dimacs,
    write_dimacs,
    max_flow,
)


def test_canonical_text_and_zero_arcs() raises:
    var empty = DimacsFlow(2, 1, 0, [])
    var blank = String("p max 2 0\nn 2 s\nn 1 t\n")
    assert_equal(write_dimacs(empty), blank)
    assert_equal(len(read_dimacs(blank).edges), 0)
    var g = read_dimacs(
        "c graph\n p max 3 4\r\nn 1 t\nn 2 s\na 2 1 04\na 2 1 6\na 1 2 0\na 2 2"
        " 9223372036854775807"
    )
    var expected = String(
        "p max 3 4\nn 2 s\nn 1 t\na 2 1 4\na 2 1 6\na 1 2 0\na 2 2"
        " 9223372036854775807\n"
    )
    var text = write_dimacs(g)
    g.edges.clear()
    assert_equal(text, expected)
    var result = read_dimacs(text)
    assert_equal(write_dimacs(result), expected)
    assert_equal(max_flow(3, result.edges, 1, 0).value, Int64(10))


def test_generated_arc_orders() raises:
    var s = UInt64(10801)
    for n in range(2, 34):
        var edges = List[CapacityEdge]()
        for m in range(65):
            var g = DimacsFlow(n, 1, n - 1 if n > 2 else 0, edges.copy())
            var text = write_dimacs(g)
            var back = read_dimacs(text)
            assert_equal(back.vertex_count, n)
            assert_equal(back.source, 1)
            assert_equal(back.sink, g.sink)
            assert_equal(len(back.edges), m)
            for i in range(m):
                assert_equal(back.edges[i].source, edges[i].source)
                assert_equal(back.edges[i].destination, edges[i].destination)
                assert_equal(back.edges[i].capacity, edges[i].capacity)
            assert_equal(write_dimacs(back), text)
            s = s * 6364136223846793005 + 1442695040888963407
            edges.append(
                CapacityEdge(Int(s >> 32) % n, Int(s >> 16) % n, Int64(s >> 1))
            )


def test_bad_public_records() raises:
    for v in [Int.min, -1, 2, Int.max]:
        with assert_raises():
            _ = write_dimacs(DimacsFlow(2, v, 1, []))
        with assert_raises():
            _ = write_dimacs(DimacsFlow(2, 0, v, []))
        with assert_raises():
            _ = write_dimacs(DimacsFlow(2, 0, 1, [CapacityEdge(0, v, 2)]))
        with assert_raises():
            _ = write_dimacs(DimacsFlow(2, 0, 1, [CapacityEdge(v, 0, 2)]))
    with assert_raises():
        _ = write_dimacs(DimacsFlow(2, 0, 0, []))
    with assert_raises():
        _ = write_dimacs(DimacsFlow(2, 0, 1, [CapacityEdge(0, 1, -1)]))
    with assert_raises():
        _ = write_dimacs(DimacsFlow(Int.max, 0, 1, []))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
