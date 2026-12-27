from std.testing import TestSuite, assert_equal, assert_true
from std.memory import ArcPointer
from datastructures import FlyweightFactory, Flyweight
from flyweight_model import Label


def collide(x: Int) -> UInt64:
    return 0


def test_exact_last_handle() raises:
    var drops = ArcPointer(0)
    var factory = FlyweightFactory[Label, True]()
    var first = factory.intern(Label(5, drops))
    var equal = factory.intern(Label(5, drops))
    assert_equal(drops[], 1)
    assert_true(first == equal)
    var another = first.copy()
    var moved = another^
    _ = first^
    _ = equal^
    assert_equal(drops[], 1)
    assert_equal(factory.collect(), 0)
    assert_equal(len(factory), 1)
    assert_equal(moved.value().id, 5)
    _ = moved^
    assert_equal(drops[], 2)
    assert_equal(len(factory), 0)
    assert_equal(factory.entry_count(), 1)
    assert_equal(factory.collect(), 1)
    assert_equal(factory.collect(), 0)
    assert_equal(factory.entry_count(), 0)
    var again = factory.intern(Label(5, drops))
    assert_equal(again.value().id, 5)
    _ = again^
    assert_equal(drops[], 3)


def held() -> Flyweight[String]:
    var f = FlyweightFactory[String, True]()
    return f.intern("survivor")


def test_outlive_owner_and_bounded_expiry() raises:
    var keep = held()
    assert_equal(keep.value(), "survivor")
    var f = FlyweightFactory[Int, True]()
    var pinned = f.intern(13)
    for i in range(10000):
        _ = f.intern(i)
        assert_true(f.entry_count() <= 64)
    assert_equal(len(f), 1)
    _ = f.collect()
    assert_equal(f.entry_count(), 1)
    assert_true(f.intern(13) == pinned)


def test_collision_model() raises:
    var f = FlyweightFactory[Int, True, collide]()
    var active = Dict[Int, Flyweight[Int]]()
    var seed = UInt64(20261227)
    for _ in range(2048):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var k = Int(seed % UInt64(107))
        if (seed >> 63) and k in active:
            _ = active.pop(k)
        else:
            var h = f.intern(k)
            assert_equal(h.value(), k)
            if k in active:
                assert_true(active[k] == h)
            active[k] = h^
        if seed % 7 == 0:
            var before = f.entry_count()
            assert_equal(f.collect(), before - len(active))
            assert_equal(f.entry_count(), len(active))
        assert_equal(len(f), len(active))
    for item in active.items():
        assert_true(f.intern(item.key) == item.value)


def test_borrow_keeps_entry_live() raises:
    var factory = FlyweightFactory[String, True]()
    var h = factory.intern("borrow")
    ref v = h.value()
    # Discard without a consuming call can leave the lifetime extended
    # until the last borrow. The factory has only a weak reference.
    _ = h^
    assert_equal(len(factory), 1)
    assert_equal(v, "borrow")
    assert_equal(len(factory), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
