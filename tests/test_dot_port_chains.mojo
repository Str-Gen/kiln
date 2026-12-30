from std.testing import TestSuite, assert_equal, assert_false, assert_raises
from datastructures import (
    DOTError,
    DOTTopology,
    DOTEndpoint,
    read_graphviz,
    read_dot_endpoint,
)


def test_chain() raises:
    var doc = read_graphviz[8](
        'digraph { edge [x=a] {edge [x=b] a:"L:R" -> b:p:sw -> a} b:n -> c }',
        ports=True,
    )
    ref g = doc.topology
    assert_equal(g.node_count(), 3)
    assert_equal(g.edge_count(), 3)
    assert_equal(g.edge(0).source_port.value().name, String("L:R"))
    assert_equal(g.edge(0).target_port.value().name, String("p"))
    assert_equal(g.edge(1).source_port.value().compass.value(), String("sw"))
    assert_false(Bool(g.edge(1).target_port))
    assert_equal(g.edge(1).attributes["x"], String("b"))
    assert_equal(g.edge(2).attributes["x"], String("a"))
    assert_equal(g.edge(2).source_port.value().name, String("n"))


def test_strict_reverse() raises:
    var doc = read_graphviz(
        (
            "strict graph { a:q -- b:p [x=y] b:t:s -- a [z=w] a -- b a:u -- a:v"
            " a -- a:w }"
        ),
        ports=True,
    )
    ref g = doc.topology
    assert_equal(g.edge_count(), 2)
    ref e = g.edge(0)
    assert_equal(e.source, 0)
    assert_equal(e.target, 1)
    assert_equal(e.source_port.value().name, String("q"))
    assert_equal(e.target_port.value().name, String("t"))
    assert_equal(e.target_port.value().compass.value(), String("s"))
    assert_equal(e.attributes["x"], String("y"))
    assert_equal(e.attributes["z"], String("w"))
    assert_equal(g.edge(1).source_port.value().name, String("u"))
    assert_equal(g.edge(1).target_port.value().name, String("w"))


def test_builder() raises:
    var g = DOTTopology(True, strict=True)
    var endpoints = List[DOTEndpoint]()
    endpoints.append(read_dot_endpoint("a:q"))
    with assert_raises(error=DOTError.short_chain()):
        _ = g.add_endpoints(endpoints)
    assert_equal(g.node_count(), 0)
    endpoints.append(read_dot_endpoint("b:w"))
    assert_equal(g.add_endpoints(endpoints), 1)
    var clone = g.copy()
    endpoints[0].port.value().name += "x"
    assert_equal(g.add_endpoints(endpoints), 0)
    assert_equal(g.edge(0).source_port.value().name, String("qx"))
    assert_equal(clone.edge(0).source_port.value().name, String("q"))
    var names: List[String] = ["a", "b"]
    assert_equal(g.add_chain(names), 0)
    assert_equal(g.edge(0).source_port.value().name, String("qx"))


def test_opt_in() raises:
    with assert_raises(error=DOTError.syntax(8)):
        _ = read_graphviz("graph {a:p}")
    var doc = read_graphviz("graph {a:p [q=w] a:x -- a:y}", ports=True)
    assert_equal(doc.topology.node_count(), 1)
    assert_equal(doc.topology.node(0).attributes["q"], String("w"))
    for s in [
        "graph {x:a:b:c}",
        "graph {a -- b:}",
        "graph {a::b}",
        "digraph {a:b -- b}",
        "graph {a:b=c}",
    ]:
        with assert_raises():
            _ = read_graphviz(s, ports=True)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
