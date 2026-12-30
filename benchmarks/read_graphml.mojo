"""GraphML reads with forward links, optional fields and long escaped values."""

from std.benchmark import keep
from std.testing import assert_equal
from datastructures import (
    GraphMLTopology,
    GraphMLKeys,
    read_graphml,
    read_property_xml,
)
from value_timing import header, measure


def _source(mode: Int, n: Int) -> String:
    var s = String("<graphml>")
    if mode:
        s.write("<key id='d' for='node' attr.name='title' attr.type='string'/>")
    s.write("<graph edgedefault='directed'>")
    for i in range(n):
        s.write("<edge source='n", i, "' target='n", (i * 7 + 3) % n, "'/>")
    var z = String("z") * 125 if mode == 2 else String()
    for i in range(n):
        s.write("<node id='n", i, "'>")
        if mode and i % 2 == 0:
            s.write("<data key='d'>", z, "A&amp;B", z, "</data>")
        s.write("</node>")
    s.write("</graph></graphml>")
    return s^


def _fold(t: GraphMLTopology, count: Int) raises -> UInt64:
    var h = UInt64(len(t.nodes()))
    h = h * 65599 + UInt64(len(t))
    h = h * 65599 + UInt64(count)
    h = h * 65599 + UInt64(t[0].target)
    return h * 65599 + UInt64(t[len(t) - 1].target)


def _case(mode: Int, n: Int) raises:
    var source = _source(mode, n)
    var tree = read_property_xml(source)
    var items = (n + 1) // 2 if mode else 0
    var expected = _fold(GraphMLTopology(tree), items)
    var reps = max(2, 512 // n)
    comptime for p in range(3):
        comptime width = (1, 16, 64)[p]

        def run() raises {source} -> UInt64:
            var doc = read_graphml[width](source)
            keep(doc)
            return _fold(doc.topology(), doc.property_count())

        assert_equal(run(), expected)
        for sample in range(-2, 7):
            measure(mode, n, width, sample, run, repetitions=reps)

    def index() raises {tree} -> UInt64:
        var keys = GraphMLKeys(tree)
        var topo = GraphMLTopology(tree)
        keep(keys)
        keep(topo)
        return _fold(topo, len(keys))

    assert_equal(index(), _fold(GraphMLTopology(tree), Int(mode != 0)))
    for sample in range(-2, 7):
        measure(mode + 3, n, 0, sample, index, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 2049]:
        for mode in range(3):
            _case(mode, n)
