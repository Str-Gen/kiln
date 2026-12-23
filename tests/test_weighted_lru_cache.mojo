from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import WeightedLRUCache
from lifetime_probe import LifetimeProbe


def test_full_width_and_replacement() raises:
    var c = WeightedLRUCache[String, List[Int]](UInt64.max)
    assert_equal(c.budget(), UInt64.max)
    _ = c.put("a", [1], UInt64.max - 1)
    _ = c.put("b", [2], 1)
    assert_equal(c.weight(), UInt64.max)
    var old = c.put("a", [3], UInt64.max)
    assert_equal(len(old), 1)
    assert_equal(old[0].key, "b")
    assert_equal(old[0].value, [2])
    assert_equal(old[0].weight, 1)
    assert_equal(c.weight(), UInt64.max)
    var copy = c.get("a")
    copy.value()[0] = 9
    assert_equal(c.peek("a")[0], 3)
    var next = c.put("c", [4], UInt64.max)
    assert_equal(next[0].weight, UInt64.max)
    assert_equal(c.keys(), [String("c")])
    assert_equal(len(c.put("c", [5], 0)), 0)
    assert_equal(c.weight(), 0)
    with assert_raises():
        _ = c.peek("missing")
    with assert_raises():
        _ = c.weight_of("missing")


def test_budget_model() raises:
    var s = UInt64(201)
    for budget in [0, 1, 7, 63, 512]:
        var c = WeightedLRUCache[Int, Int](UInt64(budget))
        var order = List[Int]()
        var values = Dict[Int, Int]()
        var weights = Dict[Int, Int]()
        for i in range(4000):
            s = s * 6364136223846793005 + 1442695040888963407
            var k = Int((s >> 32) % 31)
            var w = Int((s >> 16) % 17)
            var write = s % 3 != 0
            if write and w > budget:
                with assert_raises():
                    _ = c.put(k, i, UInt64(w))
            else:
                if k in values:
                    var j = 0
                    while order[j] != k:
                        j += 1
                    _ = order.pop(j)
                    order.append(k)
                elif write:
                    order.append(k)
                if write:
                    values[k] = i
                    weights[k] = w
                    var gone = c.put(k, i, UInt64(w))
                    var total = 0
                    for j in order:
                        total += weights[j]
                    var removed = 0
                    while total > budget:
                        var victim = order.pop(0)
                        assert_true(removed < len(gone))
                        assert_equal(gone[removed].key, victim)
                        assert_equal(gone[removed].value, values.pop(victim))
                        assert_equal(
                            gone[removed].weight, UInt64(weights[victim])
                        )
                        total -= weights.pop(victim)
                        removed += 1
                    assert_equal(len(gone), removed)
                elif i % 2:
                    var got = c.get(k)
                    assert_equal(Bool(got), k in values)
                    if got:
                        assert_equal(got.value(), values[k])
                else:
                    assert_equal(c.touch(k), k in values)
            assert_equal(len(c), len(values))
            var sum = 0
            for key in order:
                sum += weights[key]
                assert_equal(c.weight_of(key), UInt64(weights[key]))
                assert_equal(c.peek(key), values[key])
            assert_equal(c.weight(), UInt64(sum))
            assert_equal(c.keys(), order)


def _own(d: ArcPointer[List[Int]]) raises:
    var moves = ArcPointer(0)
    var c = WeightedLRUCache[Int, LifetimeProbe](5)
    for i in range(6):
        _ = c.put(i, LifetimeProbe(i, d, moves), UInt64(i != 0))
    with assert_raises():
        _ = c.put(1, LifetimeProbe(6, d, moves), 6)
    assert_equal(d[][6], 1)
    assert_equal(c.peek(1).id, 1)
    assert_equal(c.keys(), [0, 1, 2, 3, 4, 5])
    assert_true(c.touch(2))
    var e = c.put(2, LifetimeProbe(7, d, moves), 5)
    assert_equal(d[][2], 1)
    assert_equal(len(e), 5)
    var ids = List[Int]()
    for j in range(len(e)):
        ref row = e[j]
        ids.append(row.value.id)
        assert_equal(d[][row.value.id], 0)
    assert_equal(ids, [0, 1, 3, 4, 5])
    assert_equal(c.weight(), 5)
    assert_equal(c.keys(), [2])
    assert_false(c.touch(1))


def test_move_only_multi_eviction() raises:
    var d = ArcPointer(List[Int](length=8, fill=0))
    _own(d)
    for count in d[]:
        assert_equal(count, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
