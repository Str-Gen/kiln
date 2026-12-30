"""Weighted shrinking, zero-charge suffixes and dynamic replacement."""
from std.testing import TestSuite, assert_equal, assert_raises
from std.memory import ArcPointer
from datastructures import WeightedLRUCache
from lifetime_probe import LifetimeProbe


def test_full_range() raises:
    var b = WeightedLRUCache[Int, Int](0)
    assert_equal(len(b.set_budget(UInt64.max)), 0)
    _ = b.put(1, 1, 0)
    _ = b.put(2, 2, UInt64.max)
    _ = b.put(3, 3, 0)
    assert_equal(len(b.set_budget(UInt64.max)), 0)
    var outliers = b.set_budget(UInt64.max - 1)
    assert_equal(len(outliers), 2)
    assert_equal(outliers[0].key, 1)
    assert_equal(outliers[1].key, 2)
    assert_equal(outliers[1].weight, UInt64.max)
    assert_equal(len(b.set_budget(0)), 0)
    assert_equal(b.keys(), [3])
    with assert_raises():
        _ = b.put(3, 4, 1)
    assert_equal(b.peek(3), 3)
    assert_equal(b.weight(), 0)
    assert_equal(b.budget(), 0)


def test_live_changes() raises:
    var budget = 12
    var b = WeightedLRUCache[Int, Int](UInt64(budget))
    var q = List[Int]()
    var f = Dict[Int, Tuple[Int, Int]]()
    var total = 0
    for i in range(6000):
        var key = (i * 17 + i // 23) % 41
        var w = (i * 19 + i // 11) % 8
        var old = List[WeightedLRUCache[Int, Int].Entry]()
        if i % 13 == 0:
            budget = (i * 7 + i // 11) % 79
            old = b.set_budget(UInt64(budget))
        elif w <= budget:
            old = b.put(key, i, UInt64(w))
            if key in f:
                _ = q.pop(q.index(key))
                total -= f[key][1]
            q.append(key)
            total += w
            f[key] = (i, w)
        else:
            with assert_raises():
                _ = b.put(key, i, UInt64(w))
        var k = 0
        while total > budget:
            var x = q.pop(0)
            var value, weight = f.pop(x)
            assert_equal(old[k].key, x)
            assert_equal(old[k].value, value)
            assert_equal(old[k].weight, UInt64(weight))
            total -= weight
            k += 1
        assert_equal(k, len(old))
        assert_equal(b.weight(), UInt64(total))
        assert_equal(b.budget(), UInt64(budget))
        assert_equal(b.keys(), q)
        for j in q:
            assert_equal(b.peek(j), f[j][0])
            assert_equal(b.weight_of(j), UInt64(f[j][1]))


def test_move_zero_run() raises:
    var drops = ArcPointer(List[Int](length=65, fill=0))
    var moves = ArcPointer(0)
    var b = WeightedLRUCache[Int, LifetimeProbe](1)
    for i in range(65):
        _ = b.put(i, LifetimeProbe(i, drops, moves), UInt64(i == 56))
    var before = moves[]
    _ = b.set_budget(UInt64.max)
    assert_equal(before, moves[])
    var gone = b.set_budget(0)
    _ = b^
    for i in range(65):
        assert_equal(drops[][i], Int(i > 56))
    assert_equal(len(gone), 57)
    _ = gone^
    assert_equal(drops[], List[Int](length=65, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
