"""Compare scalar and masked traversal and lexical normalization."""

from std.benchmark import keep
from std.testing import assert_equal
from datastructures import WindowsPath
from value_timing import header, measure


def _case[mode: Int](n: Int) raises:
    var unit = String("a/../b\\./") if mode == 0 else String("q") * 131 + "/"
    var p = WindowsPath(String("C:/", unit * n, "tail"))
    var expected = p.lexically_normal()
    var reps = max(2, 4096 // n)
    comptime for width in [1, 16, 32, 64]:

        def traverse() raises {p} -> UInt64:
            keep(p)
            var h = UInt64(0)
            for part in p.parts[width]():
                h = h * 257 + UInt64(part.byte_length())
            return h

        def normalize() raises {p} -> UInt64:
            keep(p)
            var result = p.lexically_normal[width]()
            keep(result)
            return UInt64(
                result.root_path().byte_length()
                + result.relative_path().byte_length()
            )

        assert_equal(p.lexically_normal[width](), expected)
        for sample in range(-2, 7):
            measure(mode, n, width, sample, traverse, repetitions=reps)
            measure(mode + 2, n, width, sample, normalize, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099]:
        _case[0](n)
        _case[1](n)
