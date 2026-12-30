"""Index only declared nodes. Preserve lexical identifiers after decoding."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import GraphMLNodes, GraphMLReadError, read_property_xml

comptime E = GraphMLReadError


def _source(body: StringSpan) -> String:
    return String(
        "<graphml><graph edgedefault='undirected'>", body, "</graph></graphml>"
    )


def test_empty_and_errors() raises:
    var nodes = GraphMLNodes(read_property_xml(_source("")))
    assert_equal(len(nodes), 0)
    assert_false(Bool(nodes.index("")))
    for i in [-1, 0, Int.max]:
        with assert_raises(error=E.index()):
            _ = nodes[i]
    for s in ["<graphml/>", "<graphml><graph/><graph/></graphml>"]:
        var tree = read_property_xml(s)
        with assert_raises(error=E.graph()):
            _ = GraphMLNodes(tree)
    for s in ["<node/>", "<node id=''/>"]:
        var tree = read_property_xml(_source(s))
        with assert_raises(error=E.node(0)):
            _ = GraphMLNodes(tree)
    var dup = read_property_xml(
        _source("<node id='α'/><node id='x'/><node id='&#945;'/>")
    )
    with assert_raises(error=E.duplicate_node(2)):
        _ = GraphMLNodes(dup)


def test_opaque_ids_and_ownership() raises:
    var input = String(
        "<edge source='missing' target='a'/><node id='a'/>",
        "<node id='001'/><node id='1'/><node id='A'/><node id='a&amp;b'/>",
        "<node id='n'><graph><node id='hidden'/></graph></node>",
    )
    var t = read_property_xml(_source(input))
    var nodes = GraphMLNodes(t)
    _ = t.erase(t.child(t.root(), 0))
    var clone = nodes.copy()
    nodes = GraphMLNodes(read_property_xml(_source("")))
    assert_equal(len(nodes), 0)
    assert_equal(len(clone), 6)
    var names: List[String] = ["a", "001", "1", "A", "a&b", "n"]
    for i in range(len(names)):
        assert_equal(clone[i], names[i])
        assert_equal(clone.index(names[i]).value(), i)
    assert_false(Bool(clone.index("missing")))
    assert_false(Bool(clone.index("hidden")))


def test_permutations_and_growth() raises:
    for n in [1, 2, 4, 8, 16, 32, 64, 256, 1024]:
        for step in [1, 3, 7, 23]:
            var records = String()
            var by_id = Dict[String, Int]()
            var order = List[String]()
            for i in range(n):
                var name = String("node", (i * step + 9) % n)
                records.write("<node id='", name, "'/>")
                by_id[name.copy()] = i
                order.append(name^)
                if i % 7 == 0:
                    records.write("<!-- split --><edge source='x' target='x'/>")
            var nodes = GraphMLNodes(read_property_xml[32](_source(records)))
            assert_equal(len(nodes), len(by_id))
            for k in by_id.items():
                assert_equal(nodes.index(k.key).value(), k.value)
                assert_equal(nodes[k.value], order[k.value])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
