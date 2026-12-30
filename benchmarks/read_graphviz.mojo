"""Compare quoted tokens and complete DOT inputs across scan widths."""

from std.benchmark import keep
from datastructures import DOTLexer, read_graphviz
from value_timing import header, measure


def _case[mode: Int](n: Int) raises:
    var s = String()
    comptime if mode < 2:
        s.write('"')
        for i in range(n):
            if (i + 1) % (97 if mode == 0 else 5) == 0:
                s.write('\\"')
            else:
                s.write("a")
        s.write('"')
    else:
        s.write("digraph G {")
        for i in range(n):
            s.write(i, "->", (i + 1) % n)
            comptime if mode == 3:
                s.write('[label="', String("a") * 129, '"]')
            s.write(";")
        s.write("}")
    var reps = max(2, (4096 if mode < 2 else 128) // n)
    comptime for w in [1, 16, 32, 64]:

        def run() raises {s} -> UInt64:
            comptime if mode < 2:
                var c = DOTLexer(s)
                var t = c.next[w]()
                var sum = UInt64(0)
                for b in t.value.as_bytes():
                    sum += UInt64(b)
                keep(t)
                return sum
            else:
                var doc = read_graphviz[w](s)
                ref graph = doc.topology
                var h = UInt64(graph.node_count())
                for j in range(graph.edge_count()):
                    ref e = graph.edge(j)
                    h = h * 257 + UInt64(
                        graph.node(e.source).name.byte_length()
                    )
                    h = h * 257 + UInt64(
                        graph.node(e.target).name.byte_length()
                    )
                    comptime if mode == 3:
                        h = h * 257 + UInt64(
                            e.attributes["label"].byte_length()
                        )
                keep(doc)
                return h

        for sample in range(-2, 7):
            measure(mode, n, w, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099]:
        comptime for mode in range(4):
            _case[mode](n)
