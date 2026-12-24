"""One-shot streaming heaps and bounded selection on borrowed spans."""
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.iter import Iterator, StopIteration
from std.time import perf_counter_ns
from datastructures import partial_sort_copy
from radix_inputs import readings
from timing import header, report


@fieldwise_init
struct _Feed[origin: ImmOrigin](Iterator):
    comptime Element = Int
    var items: ImmSpan[Int, Self.origin]
    var pos: Int

    def __next__(mut self) raises StopIteration -> Int:
        if self.pos == len(self.items):
            raise StopIteration()
        self.pos += 1
        return self.items[self.pos - 1]


def _sample[
    width: Int
](values: ImmSpan[Int, _], k: Int, mode: Int, sample: Int) raises:
    var n = len(values)
    var reps = max(2, 8192 // n)
    var checksum = 0
    var start = perf_counter_ns()
    for _ in range(reps):
        var out: List[Int]
        comptime if width == 0:
            var feed = _Feed(black_box(values), 0)
            out = partial_sort_copy(feed, k)
        else:
            out = partial_sort_copy[width=width](black_box(values), k)
        keep(out)
        checksum += len(out) + out[0] + out[len(out) // 2] + out[len(out) - 1]
    var elapsed = perf_counter_ns() - start
    report(String(mode), n, String(width), sample, reps, elapsed, checksum)


def main() raises:
    header()
    for n in [7, 257, 4099, 65539]:
        var counts: List[Int] = [1, min(n, 33), max(1, n // 4), n + 3]
        for mode in range(5):
            var data = readings(n, mode)
            for i in range(len(counts)):
                for sample in range(-2, 7):
                    comptime for w in [0, 1, 4, 8, 16]:
                        _sample[w](data, counts[i], 5 * i + mode, sample)
