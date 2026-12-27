"""Time bounded construction including allocation and destruction."""
from std.benchmark import keep
from datastructures import SequenceBuilder
from value_timing import header, measure


def _case[n: Int]() raises:
    var source = List[Int](capacity=n)
    for i in range(n):
        source.append(17 * i + 5)

    def repeat() raises -> UInt64:
        var b = SequenceBuilder[Int](n)
        b.repeat(n, n + 7)
        var v = b^.finish()
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def generate() raises -> UInt64:
        var i = 0

        def term() {mut i} -> Int:
            var x = 17 * i + 5
            i += 1
            return x

        var b = SequenceBuilder[Int](n)
        b.generate(n, term)
        var v = b^.finish()
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def extend() raises {source} -> UInt64:
        var it = iter(source)
        var b = SequenceBuilder[Int](n)
        _ = b.extend(it)
        var v = b^.finish()
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def bulk() raises {source} -> UInt64:
        var b = SequenceBuilder[Int](n)
        _ = b.extend(source[:])
        var v = b^.finish()
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def fixed() raises -> UInt64:
        var b = SequenceBuilder[Int](n)
        b.repeat(n, n + 7)
        var v = b^.finish_array[n]()
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def direct_repeat() raises -> UInt64:
        var v = List[Int](length=n, fill=n + 7)
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def direct_generate() raises -> UInt64:
        var v = List[Int](capacity=n)
        for i in range(n):
            v.append(17 * i + 5)
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def direct_copy() raises {source} -> UInt64:
        var v = source.copy()
        keep(v)
        return UInt64(v[0] + v[n - 1])

    def direct_fixed() raises -> UInt64:
        var v = Array[Int, n](fill=n + 7)
        keep(v)
        return UInt64(v[0] + v[n - 1])

    for j in range(-2, 7):
        measure(0, n, 0, j, direct_repeat)
        measure(0, n, 1, j, repeat)
        measure(1, n, 0, j, direct_generate)
        measure(1, n, 1, j, generate)
        measure(2, n, 0, j, direct_copy)
        measure(2, n, 1, j, extend)
        measure(2, n, 2, j, bulk)
        measure(3, n, 0, j, direct_fixed)
        measure(3, n, 1, j, fixed)


def main() raises:
    header()
    comptime for n in [1, 17, 65, 257, 4096]:
        _case[n]()
