from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import CompositeKey, FlatMap, prefix_window


def test_all_windows() raises:
    comptime Key = CompositeKey[Int, Int]
    var m = FlatMap[Key, Int]()
    assert_equal(len(prefix_window(m, 1)), 0)
    with assert_raises():
        _ = prefix_window(m, 1, 7, 3)
    var model = Dict[Int, Int]()
    var s = UInt64(601)
    for i in range(1200):
        s = s * 6364136223846793005 + 1442695040888963407
        var id = Int((s >> 32) % 161)
        var a = id // 23
        var b = id % 23
        if i % 4:
            assert_equal(m.insert_or_assign(Key(a, b), i), id not in model)
            model[id] = i
        else:
            assert_equal(m.remove(Key(a, b)), id in model)
            if id in model:
                _ = model.pop(id)
        if i % 100 != 99:
            continue
        var ids = List[Int]()
        for k in model.keys():
            ids.append(k)
        sort(ids)
        assert_equal(len(m), len(ids))
        for first in range(-1, 8):
            for l in range(-1, 25):
                for r in range(-1, 25):
                    if r >= 0 and l > r:
                        continue
                    var lo: Optional[Int] = None
                    var hi: Optional[Int] = None
                    if l >= 0:
                        lo = l
                    if r >= 0:
                        hi = r
                    var window = prefix_window(m, first, lo, hi)
                    var expected = 0
                    for k in ids:
                        if (
                            k // 23 == first
                            and (l < 0 or l <= k % 23)
                            and (r < 0 or k % 23 < r)
                        ):
                            assert_true(expected < len(window))
                            assert_equal(window[expected].key.first, first)
                            assert_equal(window[expected].key.second, k % 23)
                            assert_equal(window[expected].value, model[k])
                            expected += 1
                    assert_equal(len(window), expected)


def test_open_and_extreme_bounds() raises:
    comptime Key = CompositeKey[String, Int]
    var m = FlatMap[Key, String]()
    _ = m.insert_or_assign(Key("z", Int.min), "min")
    _ = m.insert_or_assign(Key("z", Int.max), "max")
    _ = m.insert_or_assign(Key("a", Int.max), "left")
    assert_equal(len(prefix_window(m, String("z"))), 2)
    assert_equal(prefix_window(m, String("z"), upper=Int.max)[0].value, "min")
    assert_equal(prefix_window(m, String("z"), lower=Int.max)[0].value, "max")
    assert_equal(len(prefix_window(m, String("z"), Int.min, Int.min)), 0)
    assert_equal(len(prefix_window(m, String("z"), upper=Int.min)), 0)
    assert_equal(len(prefix_window(m, String("zz"))), 0)


@fieldwise_init
struct _Group(Comparable, Copyable, Movable):
    var tag: Int
    var calls: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        self.calls[] += 1
        return self.tag // 10 < other.tag // 10

    def __eq__(self, other: Self) -> Bool:
        return self.tag == other.tag


def test_equivalence_and_search_bound() raises:
    comptime Key = CompositeKey[_Group, Int]
    var calls = ArcPointer(0)
    var m = FlatMap[Key, Int]()
    for i in range(4096):
        assert_true(m.insert_or_assign(Key(_Group(10, calls), i), i))
    assert_false(m.insert_or_assign(Key(_Group(19, calls), 55), -7))
    calls[] = 0
    var span = prefix_window(m, _Group(15, calls), 55, 56)
    assert_true(calls[] <= 52)
    assert_equal(len(span), 1)
    assert_equal(span[0].key.first.tag, 10)
    assert_equal(span[0].value, -7)
    assert_equal(len(prefix_window(m, _Group(20, calls))), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
