"""Decode, validate and encode or reverse unaligned packed records."""

from std.benchmark import black_box, keep
from datastructures import load_integers, store_integers, swap_byte_order
from conversion_inputs import fields, score
from value_timing import header, measure


def run[d: DType, bits: Int](n: Int, mode: Int) raises:
    var a = fields[d, bits](n)
    var raw = List[UInt8](length=1 + n * (bits // 8), fill=53)
    store_integers[d, .big, bits=bits](raw, a, 1)
    var target = raw.copy()
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def load() raises {raw} -> UInt64:
                        return score(
                            load_integers[d, .big, w, bits=bits](
                                black_box(raw)[1:]
                            )
                        )

                    def store() raises {a, mut target} -> UInt64:
                        store_integers[d, .big, w, bits=bits](
                            target, black_box(a), 1
                        )
                        return score(target)

                    def swap() raises {mut target} -> UInt64:
                        swap_byte_order[bits, w](target[1:])
                        keep(target)
                        swap_byte_order[bits, w](target[1:])
                        return score(target)

                    measure(mode, n, w, sample, load)
                    measure(mode + 1, n, w, sample, store)
                    measure(mode + 2, n, w, sample, swap)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        run[.int32, 24](n, 0)
        run[.int32, 32](n, 3)
        run[.int64, 40](n, 6)
        run[.int64, 48](n, 9)
        run[.int64, 56](n, 12)
        run[.int64, 64](n, 15)
