from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import StridedView, sliced_view, pack_strided, ViewError


def test_every_logical_window() raises:
    var x = List[Int32]()
    for i in range(33):
        x.append(Int32(i * 17))
    for step in [1, 2, 3, 11, 40, Int.max]:
        for reverse in [False, True]:
            var a = StridedView(ImmSpan(x), step, start=1)
            if reverse:
                a = a.reversed()
            var all_values = pack_strided[4](a)
            for i in range(len(a) + 1):
                for end in range(i, len(a) + 1):
                    var part = sliced_view(a, i, end)
                    assert_equal(part.step(), a.step())
                    assert_equal(len(part), end - i)
                    for j in range(len(part)):
                        assert_equal(part[j], a[i + j])
                        assert_equal(part.offset(j), a.offset(i + j))
                    var packed = pack_strided[8](part)
                    assert_equal(len(packed), end - i)
                    for j in range(len(packed)):
                        assert_equal(packed[j], all_values[i + j])


def test_nested_updates_and_bad_bounds() raises:
    var x: List[Int] = [2, 3, 4, 5, 6, 7, 8]
    var source = StridedView(MutSpan(x), 2).reversed()
    var outer = sliced_view(source, 1, 4)
    var inner = sliced_view(outer, 1, 2)
    inner[0] += 11
    assert_equal(inner.offset(0), 2)
    assert_equal(x[2], 15)
    for i in [Int.min, -1, 5, Int.max]:
        with assert_raises(error=ViewError.index_out_of_bounds):
            _ = sliced_view(source, i, i)
    with assert_raises(error=ViewError.index_out_of_bounds):
        _ = sliced_view(source, 2, 1)
    assert_equal(len(sliced_view(source, 4, 4)), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
