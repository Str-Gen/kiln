from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import BuilderError, SequenceBuilder
from lifetime_probe import LifetimeProbe


def _check[n: Int]() raises:
    var b = SequenceBuilder[Int](n + 1)
    var source = iter(range(n))
    assert_equal(b.extend(source), n)
    var a = b^.finish_array[n]()
    assert_equal(len(a), n)
    for k in range(n):
        assert_equal(a[k], k)


def test_extents() raises:
    comptime for n in [0, 1, 2, 7, 32, 129]:
        _check[n]()


def _owned[n: Int](count: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer[Int](0)
    var data = List[LifetimeProbe]()
    for i in range(5):
        data.append(LifetimeProbe(i, count, moves))
    var b = SequenceBuilder[LifetimeProbe](10, data^)
    comptime if n == 5:
        var a = b^.finish_array[n]()
        for i in range(5):
            assert_equal(count[][i], 0)
            assert_equal(a[i].id, i)
    else:
        with assert_raises(error=BuilderError.length_mismatch):
            _ = b^.finish_array[n]()


def test_consumption_on_success_and_failure() raises:
    comptime for n in [4, 5, 6]:
        var count = ArcPointer(List[Int](length=5, fill=0))
        _owned[n](count)
        for value in count[]:
            assert_equal(value, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
