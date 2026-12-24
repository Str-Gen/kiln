"""One-word filters with repeated keys and several query distributions."""

from std.benchmark import black_box, keep
from datastructures import BlockedBloomFilter, UInt64BloomHash
from value_inputs import keys
from value_timing import header, measure


def run[k: Int](n: Int) raises:
    comptime Filter = BlockedBloomFilter[UInt64BloomHash, k]
    var seed = UInt64(0x76543210FEDCBA98)
    var data = keys(n, seed)
    var independent = keys(n, seed + 7)
    var mixed = independent.copy()
    for i in range(1, n, 2):
        mixed[i] = data[i]
    var bits = 16 * n + 1
    var plan = Filter(bits, seed)
    plan.insert_many(data)
    for sample in range(-2, 7):
        for turn in range(5):
            comptime for j in range(5):
                if (turn + sample + 2) % 5 == j:
                    comptime w = 1 << j

                    def build() raises {bits, seed, data} -> UInt64:
                        var filter = Filter(bits, seed)
                        filter.insert_many[w](black_box(data))
                        keep(filter)
                        return UInt64(filter.occupied())

                    def indexed() raises {plan, data} -> UInt64:
                        var result = plan.may_contain_many[w](black_box(data))
                        keep(result)
                        return UInt64(result.count())

                    def other() raises {plan, independent} -> UInt64:
                        var result = plan.may_contain_many[w](
                            black_box(independent)
                        )
                        keep(result)
                        return UInt64(result.count())

                    def alternating() raises {plan, mixed} -> UInt64:
                        var result = plan.may_contain_many[w](black_box(mixed))
                        keep(result)
                        return UInt64(result.count())

                    measure(10 * k, n, w, sample, build)
                    measure(10 * k + 1, n, w, sample, indexed)
                    measure(10 * k + 2, n, w, sample, other)
                    measure(10 * k + 3, n, w, sample, alternating)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        run[1](n)
        run[4](n)
        run[9](n)
