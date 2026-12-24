"""Summarize bandwidth in a supplied order."""

from std.benchmark import black_box, keep
from datastructures import graph_bandwidth
from layout_inputs import network, order_for
from value_timing import header, measure


def run(n: Int, mode: Int) raises:
    var graph = network(n, mode)
    var order = order_for(n, mode)
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def layout() raises {graph, order} -> UInt64:
                        var b = graph_bandwidth[w](
                            black_box(graph), black_box(order)
                        )
                        keep(b)
                        return UInt64(
                            b.bandwidth
                            + 3 * b.profile
                            + 11 * b.spans[len(b.spans) // 2]
                        )

                    measure(mode, n, w, sample, layout)


def main() raises:
    header()
    for n in [7, 67, 257, 4099]:
        for mode in range(4):
            run(n, mode)
