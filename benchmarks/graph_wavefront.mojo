"""Compute the complete wavefront for a supplied order."""

from std.benchmark import black_box, keep
from datastructures import graph_wavefront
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
                        var f = graph_wavefront[w](
                            black_box(graph), black_box(order)
                        )
                        keep(f)
                        return UInt64(
                            f.peak
                            + 3 * f.counts[len(f.counts) // 2]
                            + 11 * Int(1024 * f.mean)
                            + 17 * Int(1024 * f.rms)
                        )

                    measure(mode, n, w, sample, layout)


def main() raises:
    header()
    for n in [7, 31, 67, 257]:
        for mode in range(4):
            run(n, mode)
