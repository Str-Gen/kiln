from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import read_dimacs, max_flow


def test_comments_parallel_loops_and_flow() raises:
    var text = String(
        "c example\r\n\t p max 04 7 \r\n n 4 t\n\nc ignored\nn 1 s\na 1 2 2\na"
        " 1 2 03\na 1 3 4\na 2 4 9\na 3 4 2\na 2 2 44\na 3 1 0"
    )
    var g = read_dimacs(text)
    _ = text^
    assert_equal(g.vertex_count, 4)
    assert_equal(g.source, 0)
    assert_equal(g.sink, 3)
    assert_equal(len(g.edges), 7)
    var starts: List[Int] = [0, 0, 0, 1, 2, 1, 2]
    var ends: List[Int] = [1, 1, 2, 3, 3, 1, 0]
    var amounts: List[Int] = [2, 3, 4, 9, 2, 44, 0]
    for i in range(7):
        assert_equal(g.edges[i].source, starts[i])
        assert_equal(g.edges[i].destination, ends[i])
        assert_equal(g.edges[i].capacity, Int64(amounts[i]))
    assert_equal(max_flow(4, g.edges, 0, 3).value, Int64(7))


def test_empty_graph_and_limits() raises:
    var g = read_dimacs("p max 2 0\nn 2 s\nn 1 t", 2, 0)
    assert_equal(max_flow(2, g.edges, 1, 0).value, Int64(0))
    var text = String("p max 2 1\nn 1 s\nn 2 t\na 1 2 9223372036854775807\n")
    var h = read_dimacs(text, 2, 1, len(text.as_bytes()))
    assert_equal(max_flow(2, h.edges, 0, 1).value, Int64.max)
    with assert_raises():
        _ = read_dimacs(text, 2, 1, len(text.as_bytes()) - 1)
    with assert_raises(contains="line 1"):
        _ = read_dimacs(text, 1, 10)
    with assert_raises(contains="line 1"):
        _ = read_dimacs(text, 2, 0)
    with assert_raises():
        _ = read_dimacs(text, -1, 0)


def test_header_and_terminal_errors() raises:
    for text in [
        String(""),
        String("n 1 s"),
        String("p max 1 0"),
        String("p min 2 1"),
        String("p max 2 -1"),
        String("p max 2 0 junk"),
        String("p max 9223372036854775808 0"),
        String("p max 2 9223372036854775807"),
        String("q"),
    ]:
        with assert_raises(contains="line 1"):
            _ = read_dimacs(text)
    for record in [
        String("p max 2 0"),
        String("n 0 s"),
        String("n 3 s"),
        String("n 1 z"),
        String("n 1 s t"),
        String("a 1 2 1"),
    ]:
        with assert_raises(contains="line 2"):
            _ = read_dimacs("p max 2 1\n" + record)
    for next in [String("n 1 s"), String("n 1 t"), String("n 2 s"), String("")]:
        with assert_raises(contains="line 3"):
            _ = read_dimacs("p max 2 0\nn 1 s\n" + next)


def test_bad_arc_and_counts() raises:
    var start = String("p max 2 1\nn 1 s\nn 2 t\n")
    for record in [
        String("a 0 1 0"),
        String("a 1 3 2"),
        String("a 1 2 -1"),
        String("a 1 2 +1"),
        String("a 1 2 9223372036854775808"),
        String("a 1 2 3x"),
        String("a 1 2 3 4"),
        String("a 1 2"),
        String("a 1 2 0\0"),
        String(""),
    ]:
        with assert_raises(contains="line 4"):
            _ = read_dimacs(start + record)
    with assert_raises(contains="line 5"):
        _ = read_dimacs(start + "a 1 2 1\na 2 1 0")
    with assert_raises(contains="line 6"):
        _ = read_dimacs("p max 2 2\nn 1 s\nn 2 t\nc test\na 1 2 1")
    with assert_raises(contains="line 4"):
        _ = read_dimacs(start + "a 1 2 " + String("9") * 65537)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
