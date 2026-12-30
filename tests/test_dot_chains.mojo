"""Model named chains with a linear list of previously seen pairs."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import (
    DOTTopology,
    DOTDefaults,
    DOTScope,
    DOTError,
    read_dot_attributes,
)


def test_all_short_chains() raises:
    var labels: List[String] = ["z", "", "δ"]
    for directed in [False, True]:
        for strict in [False, True]:
            for code in range(729):
                var g = DOTTopology(directed, strict=strict)
                assert_equal(g.directed(), directed)
                assert_equal(g.strict(), strict)
                var path = List[String]()
                var nodes = List[String]()
                var pairs = List[Tuple[Int, Int]]()
                var rows = List[List[Int]]()
                var x = code
                var prev = -1
                for i in range(6):
                    var name = labels[x % 3].copy()
                    x //= 3
                    var id = 0
                    while id < len(nodes) and nodes[id] != name:
                        id += 1
                    if id == len(nodes):
                        nodes.append(name.copy())
                        rows.append(List[Int]())
                    var seen = False
                    for p in pairs:
                        if p == (prev, id) or (
                            not directed and p == (id, prev)
                        ):
                            seen = True
                    if i and not (strict and seen):
                        pairs.append((prev, id))
                        rows[prev].append(id)
                        if not directed and id != prev:
                            rows[id].append(prev)
                    prev = id
                    path.append(name^)
                assert_equal(g.add_chain(path), len(pairs))
                assert_equal(g.node_count(), len(nodes))
                assert_equal(g.edge_count(), len(pairs))
                var adj = g.adjacency()
                for j in range(len(nodes)):
                    assert_equal(g.index(nodes[j]).value(), j)
                    assert_equal(g.node(j).name, nodes[j])
                    assert_equal(adj.out_degree(j), len(rows[j]))
                    for k in range(len(rows[j])):
                        assert_equal(adj.neighbor_at(j, k), rows[j][k])
                for e in range(len(pairs)):
                    ref edge = g.edge(e)
                    assert_equal(edge.source, pairs[e][0])
                    assert_equal(edge.target, pairs[e][1])


def test_defaults_and_later_overrides() raises:
    var g = DOTTopology(False, strict=True)
    var d = DOTDefaults()
    d.set(DOTScope.node, "x", "outer")
    d.set(DOTScope.edge, "x", "edge")
    assert_equal(g.add_node("a", d), 0)
    d.set(DOTScope.node, "x", "inner")
    var path: List[String] = ["a", "b"]
    assert_equal(g.add_chain(path, d, read_dot_attributes("[y=1]")), 1)
    assert_equal(g.node(0).attributes["x"], String("outer"))
    assert_equal(g.node(1).attributes["x"], String("inner"))
    d.set(DOTScope.edge, "x", "changed")
    var back: List[String] = ["b", "a"]
    assert_equal(g.add_chain(back, d, read_dot_attributes("[y=2]")), 0)
    assert_equal(g.edge(0).attributes["x"], String("edge"))
    assert_equal(g.edge(0).attributes["y"], String("2"))
    assert_equal(g.add_node("a", d, read_dot_attributes("[x=3]")), 0)
    assert_equal(g.node(0).attributes["x"], String("3"))
    var copy = g.copy()
    assert_equal(copy.add_node("other"), 2)
    assert_false(g.index("other"))


def test_reject_short_chains_before_inserting() raises:
    var g = DOTTopology(True)
    var path = List[String]()
    for _ in range(2):
        with assert_raises(error=DOTError.short_chain()):
            _ = g.add_chain(path)
        path.append("a")
    assert_equal(g.node_count(), 0)
    for i in [-1, 0, Int.max]:
        with assert_raises(error=DOTError.index(i)):
            _ = g.node(i)
        with assert_raises(error=DOTError.index(i)):
            _ = g.edge(i)
    assert_equal(g.adjacency().vertex_count(), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
