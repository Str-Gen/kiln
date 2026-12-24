"""Select pseudo-peripheral seeds alone and with reverse ordering."""

from std.benchmark import black_box, keep
from datastructures import pseudo_peripheral_starts, auto_cuthill_mckee
from layout_inputs import network
from value_timing import header, measure


def run(n: Int, mode: Int) raises:
    var graph = network(n, mode % 4)

    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def layout() raises {graph, mode} -> UInt64:
                        if mode < 4:
                            var ids = pseudo_peripheral_starts[w](
                                black_box(graph)
                            )
                            keep(ids)
                            return UInt64(
                                len(ids) + 3 * ids[0] + 11 * ids[len(ids) // 2]
                            )
                        var r = auto_cuthill_mckee[w](black_box(graph))
                        keep(r)
                        var mid = len(r.order) // 2
                        return UInt64(
                            r.original_bandwidth
                            + 3 * r.bandwidth
                            + 11 * r.order[mid]
                            + 17 * r.inverse[mid]
                        )

                    measure(mode, n, w, sample, layout)


def main() raises:
    header()
    for n in [7, 67, 257, 4099]:
        for mode in range(8):
            run(n, mode)
