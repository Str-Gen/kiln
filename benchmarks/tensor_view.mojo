"""Pack logical rows from padded, subsampled and permuted tensor views."""

from std.benchmark import black_box, keep
from datastructures import pack_tensor
from array_inputs import tensor, tensor_data
from value_timing import header, measure


def run(n: Int, mode: Int) raises:
    var data = tensor_data(n, mode)
    var view = tensor(data, n, mode)
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def pack() raises {view} -> UInt64:
                        var p = pack_tensor[w](black_box(view))
                        keep(p)
                        var m = len(p)
                        return UInt64(m) + UInt64(
                            p[0] + 3 * p[m // 2] + 11 * p[m - 1]
                        )

                    measure(mode, n, w, sample, pack)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        for mode in range(3):
            run(n, mode)
