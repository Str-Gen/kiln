from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import FlatMultiMap, MapEntry


@fieldwise_init
struct Tag(Comparable, Copyable, Movable):
    var id: Int

    def __lt__(self, b: Self) -> Bool:
        return self.id // 4 < b.id // 4

    def __eq__(self, b: Self) -> Bool:
        return self.id == b.id


def test_stability() raises:
    var m = FlatMultiMap[Tag, Int]()
    var order = List[Int]()
    for i in range(500):
        var key = Tag(i % 4 if i < 100 else (i * 37) % 57)
        m.insert(key.copy(), i)
        order.append(i)

        def less(a: Int, b: Int) -> Bool:
            return (0 if a < 100 else (a * 37) % 57 // 4) < (
                0 if b < 100 else (b * 37) % 57 // 4
            )

        sort[stable=True](order, less)
        if i % 19 == 0:
            var a = len(order) // 4
            var b = len(order) // 2
            m.erase(a, b)
            for _ in range(b - a):
                _ = order.pop(a)
        assert_equal(len(m), len(order))
        var lo = 0
        var hi = 0
        for j in range(len(order)):
            var t = order[j]
            var k = t % 4 if t < 100 else (t * 37) % 57
            assert_equal(m[j].value, t)
            assert_equal(m[j].key.id, k)
            lo += Int(k // 4 < key.id // 4)
            hi += Int(k // 4 <= key.id // 4)
        assert_equal(m.lower_rank(key), lo)
        assert_equal(m.upper_rank(key), hi)
    var snap = m[0]
    with assert_raises():
        m.erase(1, 0)
    with assert_raises():
        m.erase(-1, 0)
    with assert_raises():
        m.erase(0, len(m) + 1)
    assert_equal(m[0].value, snap.value)
    m.erase(0, len(m))
    assert_equal(len(m), 0)
    with assert_raises():
        _ = m[0]


def test_insert_range_matches_single_insertions() raises:
    var state = UInt64(78)
    for n in [0, 1, 2, 7, 40]:
        for m in [0, 1, 2, 3, 33, 200]:
            for ids in [1, 17, 900]:
                var single = FlatMultiMap[Tag, Int]()
                for i in range(n):
                    state = state * 6364136223846793005 + 1442695040888963407
                    single.insert(Tag(Int((state >> 33) % UInt64(ids))), -i)
                var bulk = single.copy()
                var rows = List[MapEntry[Tag, Int]]()
                for i in range(m):
                    state = state * 6364136223846793005 + 1442695040888963407
                    var id = Int((state >> 33) % UInt64(ids))
                    rows.append(MapEntry(Tag(id), i))
                    single.insert(Tag(id), i)
                bulk.insert_range(rows)
                assert_equal(len(bulk), n + m)
                for i in range(n + m):
                    assert_equal(bulk[i].key.id, single[i].key.id)
                    assert_equal(bulk[i].value, single[i].value)
                if not n:
                    var built = FlatMultiMap[Tag, Int](rows)
                    assert_equal(len(built), m)
                    for i in range(m):
                        assert_equal(built[i].value, single[i].value)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
