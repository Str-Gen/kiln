"""Scan the same prebuilt path for a name, parent, or stem and extension."""

from std.benchmark import keep
from std.testing import assert_equal
from datastructures import WindowsPath
from value_timing import header, measure


def _case(n: Int) raises:
    var name = String("q") * n + ".name." + String("a") * n
    var p = WindowsPath(String("C:/tmp//") + name)
    var reps = max(8, 32768 // n)
    comptime for w in [1, 16, 32, 64]:

        def filename() raises {p} -> UInt64:
            keep(p)
            var v = p.filename[w]()
            keep(v)
            return UInt64(v.byte_length())

        def parent() raises {p} -> UInt64:
            keep(p)
            var v = p.parent_path[w]()
            keep(v)
            return UInt64(v.byte_length())

        def split_name() raises {p} -> UInt64:
            keep(p)
            var a = p.stem[w]()
            var b = p.extension[w]()
            keep(a)
            keep(b)
            return UInt64(257 * a.byte_length() + b.byte_length())

        assert_equal(filename(), UInt64(2 * n + 6))
        assert_equal(parent(), UInt64(6))
        assert_equal(split_name(), UInt64(257 * (n + 5) + n + 1))
        for sample in range(-2, 7):
            measure(0, n, w, sample, filename, repetitions=reps)
            measure(1, n, w, sample, parent, repetitions=reps)
            measure(2, n, w, sample, split_name, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099]:
        _case(n)
