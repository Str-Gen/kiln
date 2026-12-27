from std.testing import (
    TestSuite,
    assert_true,
    assert_equal,
    assert_raises,
    assert_false,
)
from std.memory import ArcPointer
from datastructures import ObjectPool, PoolError, PoolKey, SlotArena, SlotKey
from lifetime_probe import LifetimeProbe


def test_existing_arena_and_block_retirement() raises:
    var pool = ObjectPool[Int, 7]()
    var arena = SlotArena[Int]()
    var keys = List[PoolKey]()
    var refs = List[SlotKey]()
    for i in range(700):
        keys.append(pool.insert(i * 3))
        refs.append(arena.insert(i * 3))
    assert_equal(pool.block_count(), 100)
    for i in range(700):
        if i // 7 % 2 == 0:
            assert_equal(pool.remove(keys[i]), arena.remove(refs[i]))
        else:
            pool[keys[i]] += 5
            arena[refs[i]] += 5
    assert_equal(pool.release_empty(), 50)
    assert_equal(pool.capacity(), 350)
    assert_equal(arena.slot_count(), 700)
    for i in range(350):
        var newer = pool.insert(i)
        assert_equal(pool[newer], i)
    assert_equal(pool.block_count(), 100)
    for i in range(700):
        assert_equal(pool.contains(keys[i]), arena.contains(refs[i]))
        if i // 7 % 2:
            assert_equal(pool[keys[i]], arena[refs[i]])
        else:
            with assert_raises[PoolError]():
                _ = pool[keys[i]]


def use_objects(
    drops: ArcPointer[List[Int]], moves: ArcPointer[Int]
) raises -> PoolKey:
    var pool = ObjectPool[LifetimeProbe, 5]()
    var keys = List[PoolKey]()
    keys.append(pool.insert(LifetimeProbe(0, drops, moves)))
    moves[] = 0
    var later = ArcPointer(0)
    for i in range(1, 210):
        keys.append(pool.insert(LifetimeProbe(i, drops, later)))
        assert_equal(pool[keys[0]].id, 0)
    var moved = pool^
    assert_equal(moves[], 0)
    for i in range(0, 210, 5):
        for j in range(5):
            if i % 10 == 0 or j != 0:
                moved.destroy(keys[i + j])
    assert_equal(moved.release_empty(), 21)
    for i in range(210):
        var live = i % 10 == 5
        assert_equal(moved.contains(keys[i]), live)
        assert_equal(drops[][i], Int(not live))
    assert_equal(moves[], 0)
    var take = moved.remove(keys[5])
    assert_equal(take.id, 5)
    assert_equal(drops[][5], 0)
    _ = take^
    assert_equal(drops[][5], 1)
    return keys[15].copy()


def test_payload_destruction() raises:
    var drops = ArcPointer(List[Int](length=210, fill=0))
    var moves = ArcPointer(0)
    var key = use_objects(drops, moves)
    for count in drops[]:
        assert_equal(count, 1)
    var other = ObjectPool[Int, 5]()
    var own = other.insert(42)
    assert_false(other.contains(key))
    assert_true(other.contains(own))


def test_stale_and_foreign_handles() raises:
    var pool = ObjectPool[String, 2]()
    var other = ObjectPool[String, 2]()
    var foreign = other.insert("x")
    var first = pool.insert("one")
    pool.destroy(first)
    var second = pool.insert("two")
    for x in [first.copy(), foreign.copy()]:
        with assert_raises[PoolError]():
            pool.destroy(x)
        with assert_raises[PoolError]():
            _ = pool.remove(x)
    assert_equal(pool[second], "two")
    assert_equal(other[foreign], "x")
    assert_equal(pool.release_empty(), 0)
    pool.destroy(second)
    assert_equal(pool.release_empty(), 1)
    var next = pool.insert("next")
    assert_true(first != next and second != next)


def test_exhausted_ticket_space_preserves_values() raises:
    var owner = ObjectPool[Int, 2]()
    owner._pool.serial = (Int.max >> 6) - 1
    var last = owner.insert(13)
    with assert_raises[PoolError]():
        _ = owner.insert(4)
    assert_equal(len(owner), 1)
    assert_equal(owner.remove(last), 13)
    assert_equal(owner.release_empty(), 1)
    with assert_raises[PoolError]():
        _ = owner.insert(5)
    assert_false(owner.contains(last))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
