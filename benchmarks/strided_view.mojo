"""Pack a strided integer view."""

from std.benchmark import black_box
from std.collections import ImmSpan
from datastructures import StridedView, pack_strided
from view_inputs import source, spacing, start
from view_timing import score
from value_timing import header, measure


def run(n: Int, j: Int) raises:
    var xs = source(n, j)
    var a = StridedView[Int, _](ImmSpan(xs), spacing(j), start=start(n, j))

    for sample in range(-2, 7):
        for turn in range(6):
            comptime for p in range(6):
                if (turn + sample + 2) % 6 == p:
                    comptime w = (1 << p) // 2

                    def consume() raises {a} -> UInt64:
                        comptime if w == 0:
                            var values = List[Int](capacity=len(a))
                            for x in black_box(a):
                                values.append(x)
                            return score(values)
                        else:
                            return score(pack_strided[w](black_box(a)))

                    measure(j, n, w, sample, consume)


def main() raises:
    header()
    for n in [7, 65, 1027, 65539]:
        for j in [0, 4, 5, 7]:
            run(n, j)
