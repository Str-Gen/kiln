"""Read and emit parallel DOT edges with short and long endpoint annotations."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import read_graphviz, write_dot_document
from value_timing import header, measure


def _case[w: Int](n: Int, long: Bool) raises:
    var port = String("P:x")
    if long:
        port += String("a") * 256
    var line = String('  "a":"') + port + '":"ne" -> "b":"out";\n'
    var text = String('digraph {\n  "a";\n  "b";\n') + line * n + "}\n"
    var doc = read_graphviz[w](text, ports=True)
    assert_equal(doc.topology.edge_count(), n)
    assert_equal(write_dot_document[w](doc), text)

    def read() raises {text} -> UInt64:
        var d = read_graphviz[w](text, ports=True)
        ref g = d.topology
        keep(g)
        var k = g.edge_count()
        var h = UInt64(k) * 257 + UInt64(g.node_count())
        h = h * 257 + UInt64(
            g.edge(k // 2).source_port.value().name.byte_length()
        )
        return h * 257 + UInt64(
            g.edge(k - 1).target_port.value().name.byte_length()
        )

    def emit() raises {doc} -> UInt64:
        var s = write_dot_document[w](doc)
        keep(s)
        var b = s.as_bytes()
        var k = len(b)
        var h = UInt64(k) * 257 + UInt64(b[0])
        h = h * 257 + UInt64(b[k // 2])
        return h * 257 + UInt64(b[k - 1])

    var reps = max(2, 512 // n)
    for sample in range(-2, 7):
        measure(2 * Int(long), n, w, sample, read, repetitions=reps)
        measure(2 * Int(long) + 1, n, w, sample, emit, repetitions=reps)


def main() raises:
    header()
    for n in [1, 33, 1025, 4099]:
        for long in [False, True]:
            comptime for w in [1, 16, 32, 64]:
                _case[w](n, long)
