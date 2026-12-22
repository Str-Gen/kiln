from std.memory import ArcPointer
from std.memory.arc_pointer import WeakPointer
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    PersistentSegmentTree,
    Monoid,
    IntSum,
    IntMin,
    SegmentTree,
)


struct _Tags(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def test_snapshot_order_and_ownership() raises:
    comptime T = PersistentSegmentTree[_Tags]
    var values = List[String](capacity=65537)
    for i in range(19):
        values.append("[" + String(i) + "]")
    var root = T(values[1:18])
    var copy = root.copy()
    var tag = String("mutable")
    var fork = root.updated(9, tag)
    var grandchild = fork.updated(11, "R")
    var sibling = root.updated(0, "L")
    tag += "*"
    values.clear()
    root = T()
    assert_equal(root.aggregate_all(), "")
    var result = grandchild.get(9)
    result += "!"
    assert_true(result != fork.get(9))
    for k in range(4):
        var t = copy.copy()
        if k == 1:
            t = fork.copy()
        elif k == 2:
            t = grandchild.copy()
        elif k == 3:
            t = sibling.copy()
        assert_equal(len(t), 17)
        for l in range(18):
            var text = String()
            for r in range(l, 18):
                assert_equal(t.query(l, r), text)
                if r < 17:
                    if k == 3 and r == 0:
                        text += "L"
                    elif (k == 1 or k == 2) and r == 9:
                        text += "mutable"
                    elif k == 2 and r == 11:
                        text += "R"
                    else:
                        text += "[" + String(r + 1) + "]"
            if l == 0:
                assert_equal(t.aggregate_all(), text)


def test_branching_against_flat_history() raises:
    comptime T = PersistentSegmentTree[IntSum]
    var seed = UInt64(7101)
    for n in [1, 2, 3, 7, 8, 9, 16, 31, 32, 33, 65]:
        var data = List[Int](length=n, fill_with=lambda i: i - n // 2)
        var trees = List[T]()
        var snapshots = List[List[Int]]()
        trees.append(T(data))
        snapshots.append(data^)
        for edit in range(240):
            seed = seed * 6364136223846793005 + 1442695040888963407
            var parent = Int(seed >> 32) % len(trees)
            var index = Int(seed >> 16) % n
            var replacement = Int(seed & 1023) - 512
            var flat = snapshots[parent].copy()
            flat[index] = replacement
            var next = trees[parent].updated(index, replacement)
            snapshots.append(flat^)
            trees.append(next^)
        for j in range(len(trees)):
            ref values = snapshots[j]
            ref t = trees[j]
            assert_equal(len(t), n)
            for i in range(n):
                assert_equal(t.get(i), values[i])
                var total = 0
                for r in range(i, n + 1):
                    assert_equal(t.query(i, r), total)
                    if r < n:
                        total += values[r]
                if i == 0:
                    assert_equal(t.aggregate_all(), total)
            assert_equal(t.query(n, n), 0)


@fieldwise_init
struct _Probe(Copyable, Movable):
    var value: Int
    var tag: ArcPointer[Int]


struct _Counted(Monoid):
    comptime Value = _Probe

    @staticmethod
    def identity() -> _Probe:
        return _Probe(0, ArcPointer(0))

    @staticmethod
    def combine(a: _Probe, b: _Probe) -> _Probe:
        return _Probe(a.value + b.value, a.tag.copy())


def test_node_sharing_and_reclamation() raises:
    # Each live stored value owns exactly one reference to the same tag.
    comptime T = PersistentSegmentTree[_Counted]
    var tag = ArcPointer(42)
    var observer = WeakPointer[Int](downgrade=tag)
    var data = List[_Probe](length=7, fill=_Probe(1, tag))
    var versions = List[T]()
    versions.append(T(data))
    data.clear()
    assert_equal(observer.strong_count(), UInt64(1 + 13))
    var alias = versions[0].copy()
    versions.append(alias^)
    assert_equal(observer.strong_count(), UInt64(1 + 13))
    var left = versions[0].updated(0, _Probe(3, tag))
    versions.append(left^)
    assert_equal(observer.strong_count(), UInt64(1 + 13 + 3))
    var right = versions[1].updated(6, _Probe(7, tag))
    versions.append(right^)
    assert_equal(observer.strong_count(), UInt64(1 + 13 + 3 + 4))
    versions[0] = T()
    assert_equal(observer.strong_count(), UInt64(1 + 20))
    versions[1] = T()
    assert_equal(observer.strong_count(), UInt64(1 + 19))
    assert_equal(versions[3].aggregate_all().value, 13)
    versions[3] = T()
    assert_equal(observer.strong_count(), UInt64(1 + 13))
    assert_equal(versions[2].aggregate_all().value, 9)
    versions.clear()
    assert_equal(observer.strong_count(), UInt64(1))
    assert_equal(tag[], 42)


def test_invalid_empty_and_long_paths() raises:
    comptime T = PersistentSegmentTree[IntMin]
    var empty = T(List[Int]())
    assert_equal(empty.aggregate_all(), Int.max)
    assert_equal(empty.query(0, 0), Int.max)
    with assert_raises():
        _ = empty.get(0)
    with assert_raises():
        _ = empty.updated(0, 1)
    var values = List[Int](length=65537, fill_with=lambda i: 65537 - i)
    var tree = T(values)
    var model = SegmentTree[IntMin](values)
    for bad in [Int.min, -1, 65537, Int.max]:
        with assert_raises():
            _ = tree.get(bad)
        with assert_raises():
            _ = tree.updated(bad, -1)
    for bad in [Int.min, -1, 65538, Int.max]:
        with assert_raises():
            _ = tree.query(0, bad)
        with assert_raises():
            _ = tree.query(bad, bad)
    with assert_raises():
        _ = tree.query(5, 3)
    var latest = tree.copy()
    for i in range(4096):
        var j = (i * 1009) % 65537
        latest = latest.updated(j, -i)
        model.set(j, -i)
        assert_equal(latest.aggregate_all(), model.query(0, len(values)))
        assert_equal(latest.query(0, j), model.query(0, j))
    assert_equal(tree.aggregate_all(), 1)
    assert_equal(tree.get(0), 65537)
    assert_equal(tree.get(65536), 1)


@fieldwise_init
struct _Unit(Copyable, Movable):
    pass


struct _Units(Monoid):
    comptime Value = _Unit

    @staticmethod
    def identity() -> _Unit:
        return _Unit()

    @staticmethod
    def combine(a: _Unit, b: _Unit) -> _Unit:
        return _Unit()


def test_zero_sized_values_and_version_pruning() raises:
    for n in [0, 1, 3, 17]:
        var t = PersistentSegmentTree[_Units](
            List[_Unit](length=n, fill=_Unit())
        )
        for i in range(n):
            var fork = t.updated(i, _Unit())
            assert_equal(len(fork), n)
            _ = fork.query(i, n)
            _ = fork.get(i)
        _ = t.query(0, n)

    var tag = ArcPointer(42)
    var observer = WeakPointer[Int](downgrade=tag)
    comptime T = PersistentSegmentTree[_Counted]
    for n in [1, 2, 7, 8, 9, 31, 32, 33, 513]:
        var t = T(List[_Probe](length=n, fill=_Probe(1, tag)))
        var branches = List[T]()
        var expected = 2 * n
        for i in range(n):
            branches.append(t.updated(i, _Probe(i, tag)))
            var a = 0
            var b = n
            expected += 1
            while b - a > 1:
                var m = (a + b) // 2
                if i < m:
                    b = m
                else:
                    a = m
                expected += 1
            assert_equal(observer.strong_count(), UInt64(expected))
        branches.clear()
        assert_equal(observer.strong_count(), UInt64(2 * n))
        assert_equal(t.aggregate_all().value, n)
    assert_equal(observer.strong_count(), UInt64(1))
    assert_equal(tag[], 42)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
