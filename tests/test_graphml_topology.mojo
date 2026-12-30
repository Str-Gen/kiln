"""Permute order, preserve multigraphs and check all endpoint pairs."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import GraphMLTopology, GraphMLReadError, read_property_xml

comptime E = GraphMLReadError


def _wrap(body: StringSpan, directed: Bool = True) -> String:
    return String(
        "<graphml><graph edgedefault='",
        "directed" if directed else "undirected",
        "'>",
        body,
        "</graph></graphml>",
    )


def _error(record: StringSpan, err: E) raises:
    var s = String(
        "<edge source='a' target='b' id='known'/>",
        record,
        "<node id='a'/><node id='b'/>",
    )
    var tree = read_property_xml(_wrap(s))
    with assert_raises(error=err):
        _ = GraphMLTopology(tree)


def test_errors_and_empty() raises:
    for s in [
        "<graphml><graph/></graphml>",
        "<graphml><graph edgedefault='either'/></graphml>",
    ]:
        var tree = read_property_xml(s)
        with assert_raises(error=E.graph()):
            _ = GraphMLTopology(tree)
    _error("<edge source='a'/>", E.edge(1))
    _error("<edge source='' target='b'/>", E.edge(1))
    _error("<edge source='a' target='b' id=''/>", E.edge(1))
    _error("<edge source='a' target='c'/>", E.endpoint(1))
    _error("<edge source='c' target='a'/>", E.endpoint(1))
    _error("<edge source='a' target='a' id='known'/>", E.duplicate_edge(1))
    _error("<edge source='a' target='a' directed='no'/>", E.direction(1))
    _error("<edge source='a' target='a' directed='0'/>", E.direction(1))
    var empty = GraphMLTopology(read_property_xml(_wrap("", False)))
    assert_equal(len(empty), 0)
    assert_equal(empty.adjacency().vertex_count(), 0)
    assert_false(empty.directed())
    for i in [-1, 0, Int.max]:
        with assert_raises(error=E.index()):
            _ = empty[i]


def test_declared_order_and_ids() raises:
    var doc = String(
        "<edge source='n0' target='Z' directed='1' id='e9'/>",
        "<node id='Z'/><node id='n0'/><edge source='n0' target='Z'/>",
        "<node id='e9'/><edge source='Z' target='Z' id='λ' directed='true'/>",
    )
    var t = GraphMLTopology(read_property_xml(_wrap(doc)))
    var copy = t.copy()
    assert_equal(len(t.nodes()), 3)
    assert_equal(len(copy), 3)
    assert_equal(copy[0].source, 1)
    assert_equal(copy[0].target, 0)
    assert_equal(copy[0].id.value(), "e9")
    assert_false(Bool(copy[1].id))
    assert_false(Bool(copy.edge_index("")))
    assert_equal(copy.edge_index("e9").value(), 0)
    assert_equal(copy.edge_index("λ").value(), 2)
    var graph = copy.adjacency()
    assert_equal(graph.vertex_count(), 3)
    assert_equal(graph.out_degree(2), 0)
    assert_equal(graph.out_degree(1), 2)
    assert_equal(graph.out_degree(0), 1)
    graph.add_edge(2, 1)
    assert_equal(len(copy), 3)


def test_all_ordered_pairs() raises:
    for directed in [False, True]:
        for mask in range(729):
            var order: List[String] = ["z", "b", "a"]
            var rows = List[List[Int]]()
            for _ in range(3):
                rows.append(List[Int]())
            var s = String()
            var code = mask
            var starts = List[Int]()
            var ends = List[Int]()
            for i in range(3):
                var u = code % 3
                var v = (code // 3) % 3
                code //= 9
                s.write(
                    "<edge source='",
                    order[u],
                    "' target='",
                    order[v],
                    "' directed='",
                    Int(directed),
                    "'/>",
                )
                starts.append(u)
                ends.append(v)
                rows[u].append(v)
                if not directed and u != v:
                    rows[v].append(u)
                s.write("<node id='", order[i], "'/>")
            var topo = GraphMLTopology(
                read_property_xml[32](_wrap(s, directed))
            )
            assert_equal(len(topo), 3)
            assert_equal(topo.directed(), directed)
            var graph = topo.adjacency()
            for i in range(3):
                assert_equal(topo[i].source, starts[i])
                assert_equal(topo[i].target, ends[i])
                assert_equal(graph.out_degree(i), len(rows[i]))
                for j in range(len(rows[i])):
                    assert_equal(graph.neighbor_at(i, j), rows[i][j])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
