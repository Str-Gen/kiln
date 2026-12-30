"""Stable orders over slot IDs, including fallible move-only projections."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import PropertyTree, PropertyKind, PropertyError, SlotKey
from lifetime_probe import LifetimeProbe


def test_order_and_first_match() raises:
    var names: List[String] = ["", "z", "a", "aa", "A", "a\0", "ø", "猫"]
    for n in [0, 1, 2, 7, 23, 31, 32, 33, 65, 257]:
        var t = PropertyTree()
        var parent = t.append(t.root(), "items", "p")
        var ids = List[SlotKey]()
        var labels = List[String]()
        var oracle = List[Int]()
        for i in range(n):
            var name = names[(i * 13 + i // 5) % len(names)].copy()
            labels.append(name.copy())
            var c = t.append(parent, name^, String(i))
            ids.append(c.copy())
            _ = t.append(c, "x", String(3 * i), kind=PropertyKind.text)
            var k = len(oracle)
            while k and labels[i] < labels[oracle[k - 1]]:
                k -= 1
            oracle.insert(k, i)
        t.sort_children(parent)
        t.sort_children(parent)
        var ordered = labels.copy()
        sort[stable=True](Span(ordered))
        var counts = Dict[String, Int]()
        for i in range(n):
            ref expected = ids[oracle[i]]
            assert_true(t.child(parent, i) == expected)
            assert_true(t.parent(expected).value() == parent)
            assert_equal(t.key(expected), ordered[i])
            assert_equal(t.value(t.child(expected, 0)), String(oracle[i] * 3))
            assert_equal(t.kind(t.child(expected, 0)), PropertyKind.text)
            var rank = counts.get(ordered[i], 0)
            assert_true(t.find(parent, ordered[i], rank).value() == expected)
            counts[ordered[i].copy()] = rank + 1


def test_moved_keys_and_failures() raises:
    for stop in range(0, 42):
        var t = PropertyTree()
        var r = t.root()
        var rows = List[SlotKey]()
        for i in range(41):
            rows.append(t.append(r, "row", String(i)))
        var seen = List[Int]()
        var drops = ArcPointer(List[Int](length=41, fill=0))
        var moves = ArcPointer(0)

        def project(
            name: String, value: String
        ) raises {mut seen, drops, moves, stop} -> LifetimeProbe:
            assert_equal(name, "row")
            var i = Int(value)
            seen.append(i)
            if i == stop:
                raise Error("projection")
            return LifetimeProbe(i, drops, moves)

        def higher(a: LifetimeProbe, b: LifetimeProbe) -> Bool:
            return a.id % 5 > b.id % 5

        if stop < 41:
            with assert_raises():
                t.sort_children(r, key=project, less=higher)
            assert_true(t.find(r, "row").value() == rows[0])
            for i in range(41):
                assert_true(t.child(r, i) == rows[i])
        else:
            t.sort_children(r, key=project, less=higher)
            var pos = 0
            for key in range(4, -1, -1):
                for i in range(key, 41, 5):
                    assert_true(t.child(r, pos) == rows[i])
                    assert_true(t.find(r, "row", pos).value() == rows[i])
                    pos += 1
        assert_equal(len(seen), min(stop + 1, 41))
        for i in range(len(seen)):
            assert_equal(seen[i], i)
        for i in range(41):
            assert_equal(drops[][i], Int(i < stop))


def test_skip_short_and_invalid() raises:
    var t = PropertyTree()
    var foreign = PropertyTree()
    var r = t.root()
    var calls = 0

    def counted(k: String, v: String) raises {mut calls} -> Int:
        calls += 1
        return 0

    t.sort_children(r, key=counted, less=lambda a, b: a < b)
    var stale = t.append(r, "a")
    t.sort_children(r, key=counted, less=lambda a, b: a < b)
    _ = t.erase(stale)
    with assert_raises(error=PropertyError.invalid_node):
        t.sort_children(stale)
    with assert_raises():
        t.sort_children(foreign.root(), key=counted, less=lambda a, b: a < b)
    assert_equal(calls, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
