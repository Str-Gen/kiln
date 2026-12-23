from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import OrderedMultiSet
from test_ordered_collections import audit


def test_every_partial_level() raises:
    comptime Bag = OrderedMultiSet[Int]
    for n in range(514):
        var values = List[Int]()
        var runs = List[Tuple[Int, Int]]()
        for i in range(n):
            values.append(i // 5)
            if i % 5 == 0:
                runs.append((i // 5, min(5, n - i)))
        var m = Bag.from_sorted_runs(runs)
        audit(m._tree)
        assert_equal(m.values(), values)
        var direct = Bag.from_sorted(values)
        audit(direct._tree)
        assert_equal(direct.values(), values)
        for k in range(n // 5 + 2):
            assert_equal(m.count(k), min(5, max(0, n - 5 * k)))
        m.insert(-1)
        m.insert(n)
        assert_true(m.remove_one(-1))
        assert_true(m.remove_one(n))
        audit(m._tree)
        assert_equal(m.values(), values)
    for n in [1023, 1024, 1025, 4095, 4096, 4097]:
        var m = Bag.from_sorted_runs([(1, n)])
        while len(m):
            assert_true(m.remove_one(1))
            if len(m) % 251 == 0:
                audit(m._tree)


@fieldwise_init
struct _Tag(Comparable, Copyable, Movable):
    var rank: Int
    var stamp: Int
    var calls: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.stamp == other.stamp


def test_stability_and_comparisons() raises:
    comptime Bag = OrderedMultiSet[_Tag]
    var calls = ArcPointer(0)
    var runs = List[Tuple[_Tag, Int]]()
    var expected = List[Int]()
    var a = List[_Tag]()
    var b = List[_Tag]()
    var model = List[_Tag]()
    for i in range(1024):
        runs.append((_Tag(i // 9, i, calls), i % 7 + 1))
        for _ in range(i % 7 + 1):
            expected.append(i)
        a.append(_Tag(i // 4, i, calls))
        b.append(_Tag(i // 3, 1024 + i, calls))
    var m = Bag.from_sorted_runs(runs)
    assert_equal(calls[], 1023)
    var observed = m.values()
    assert_equal(len(observed), len(expected))
    for j in range(len(expected)):
        assert_equal(observed[j].stamp, expected[j])
    calls[] = 0
    var merged = Bag.from_sorted(a, b)
    assert_true(calls[] < 4096)
    for x in a:
        model.append(x.copy())
    for y in b:
        model.append(y.copy())
    sort[stable=True](model)
    var got = merged.values()
    assert_equal(len(got), len(model))
    for i in range(len(got)):
        assert_equal(got[i].stamp, model[i].stamp)
    audit(merged._tree)
    assert_true(merged.remove_one(_Tag(0, -1, calls)))
    assert_equal(merged.lower_bound(_Tag(0, -1, calls)).value().stamp, 1)


def test_invalid_and_snapshots() raises:
    comptime Bag = OrderedMultiSet[Int]
    with assert_raises():
        _ = Bag.from_sorted([2, 4, 3])
    with assert_raises():
        _ = Bag.from_sorted([2, 4], [1, 0])
    with assert_raises():
        _ = Bag.from_sorted_runs([(5, 4), (1, 2)])
    with assert_raises():
        _ = Bag.from_sorted_runs([(1, 2), (2, 0)])
    with assert_raises():
        _ = Bag.from_sorted_runs([(1, -1)])
    with assert_raises():
        _ = Bag.from_sorted_runs([(1, 1), (2, Int.max)])
    var runs: List[Tuple[String, Int]] = [(String("a"), 2), (String("b"), 3)]
    var m = OrderedMultiSet[String].from_sorted_runs(runs)
    runs[0][0] = "changed"
    assert_equal(m.count("a"), 2)
    assert_equal(m.count("b"), 3)
    assert_equal(len(Bag.from_sorted([], [])), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
