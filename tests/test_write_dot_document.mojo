from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import DOTError, read_graphviz, write_dot_document


def test_literal() raises:
    var empty = read_graphviz("graph {}")
    assert_equal(write_dot_document(empty), String("graph {\n}\n"))
    var doc = read_graphviz(
        'strict digraph "G:1" { graph [name=top] "a:b":out -> b:in:ne [x=1] }',
        ports=True,
    )
    var expected = String(
        'strict digraph "G:1" {\n  graph ["name"="top"];\n  "a:b";\n  "b";\n '
        ' "a:b":"out" -> "b":"in":"ne" ["x"="1"];\n}\n'
    )
    assert_equal(write_dot_document(doc), expected)


def test_scopes_and_ports() raises:
    var doc = read_graphviz(
        (
            'strict graph "" { isolate {node [s=t] a:old -- b:"":_ -- "edge":w'
            " [x=y]} b -- a:new }"
        ),
        ports=True,
    )
    var text = write_dot_document(doc)
    var result = read_graphviz(text, ports=True)
    ref g = result.topology
    assert_true(g.strict())
    assert_equal(result.name.value(), String(""))
    assert_equal(g.node_count(), 4)
    assert_equal(g.edge_count(), 2)
    assert_equal(g.node(0).name, String("isolate"))
    assert_equal(len(g.node(0).attributes), 0)
    assert_equal(g.node(3).attributes["s"], String("t"))
    assert_equal(g.edge(0).source_port.value().name, String("new"))
    assert_equal(g.edge(0).target_port.value().name, String(""))
    assert_equal(g.edge(1).source_port.value().compass.value(), String("_"))
    assert_equal(g.edge(1).target_port.value().name, String("w"))
    assert_equal(g.edge(1).attributes["x"], String("y"))


def test_quoting() raises:
    var doc = read_graphviz("digraph { a -> b a:s -> b:n }", ports=True)
    for n in range(66):
        var value = String("x") * n + 'α:"a"\\N\\\\\nβ'
        doc.name = value.copy()
        doc.attributes['k:"'] = value.copy()
        var scalar = write_dot_document(doc)
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            var text = write_dot_document[w](doc)
            assert_equal(text, scalar)
        var r = read_graphviz(scalar, ports=True)
        assert_equal(r.name.value(), value)
        assert_equal(r.attributes['k:"'], value)
        assert_equal(r.topology.edge_count(), 2)


def test_rejection() raises:
    var doc = read_graphviz("graph {}")
    for x in ["ab\\", 'ab\\"', "ab\\\n"]:
        doc.name = x
        with assert_raises(error=DOTError.unrepresentable(2)):
            _ = write_dot_document(doc)
        assert_equal(doc.name.value(), x)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
