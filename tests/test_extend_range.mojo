from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import SequenceBuilder, generated
from lifetime_probe import LifetimeProbe


def test_exact_pulls_and_resume() raises:
    var i = ArcPointer[Int](0)

    def make() {i} -> Int:
        i[] += 1
        return i[]

    var source = generated(9, make)
    var a = SequenceBuilder[Int](3)
    a.repeat(1, -1)
    assert_equal(a.extend(source), 2)
    assert_equal(a.extend(source), 0)
    assert_equal(i[], 2)
    var x: List[Int] = [-1, 1, 2]
    assert_equal(a^.finish(), x)
    var b = SequenceBuilder[Int](11)
    assert_equal(b.extend(source), 7)
    assert_equal(b.extend(source), 0)
    assert_equal(i[], 9)
    var y: List[Int] = [3, 4, 5, 6, 7, 8, 9]
    assert_equal(b^.finish(), y)


def test_exhaustion_and_empty_limit() raises:
    for size in range(0, 33):
        var source = iter(range(7, 44))
        var b = SequenceBuilder[Int](size)
        assert_equal(b.extend(source), size)
        assert_equal(next(source), 7 + size)
        var v = b^.finish()
        for k in range(size):
            assert_equal(v[k], 7 + k)


def _take(count: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer[Int](0)
    var x = List[LifetimeProbe]()
    for i in range(12):
        x.append(LifetimeProbe(i, count, moves))
    var source = iter(x^)
    var a = SequenceBuilder[LifetimeProbe](5)
    assert_equal(a.extend(source), 5)
    var values = a^.finish()
    var item = next(source)
    assert_equal(item.id, 5)
    for i in range(5):
        assert_equal(values[i].id, i)


def test_move_only_remainder() raises:
    var count = ArcPointer(List[Int](length=12, fill=0))
    _take(count)
    for n in count[]:
        assert_equal(n, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()


def test_bounded_copy() raises:
    var items: List[List[Int]] = [[3], [7, 4], [12]]
    var b = SequenceBuilder[List[Int]](2)
    assert_equal(b.extend(items[:]), 2)
    assert_equal(b.extend(items[:]), 0)
    items[0].append(6)
    var expected: List[List[Int]] = [[3], [7, 4]]
    assert_equal(b^.finish(), expected)
