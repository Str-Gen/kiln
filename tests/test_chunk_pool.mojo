from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import ChunkPool, PoolKey, PoolError


def test_free_set_and_disjoint_runs() raises:
    comptime slots = 11
    var pool = ChunkPool[3, slots]()
    var keys = List[PoolKey]()
    var offsets = List[Int]()
    var live = Dict[Int, Int]()
    var blocks = Set[Int]()
    var occupied = Set[Int]()
    var seed = UInt64(401)
    for step in range(4096):
        seed = seed * UInt64(6364136223846793005) + 1442695040888963407
        if not offsets or (seed >> 62) < 2:
            var count = 1 + Int((seed >> 21) % UInt64(slots))
            var key = pool.acquire(count)
            var block = key._block._slot
            if block not in blocks:
                # A new block is needed only if no old block can fit.
                for old in blocks:
                    var free = 0
                    for i in range(slots):
                        free = 0 if old * slots + i in occupied else free + 1
                        assert_true(free < count)
                blocks.add(block)
            assert_equal(key.slots(), count)
            assert_true(0 <= key._start and key._start + count <= slots)
            for i in range(count):
                var pos = block * slots + key._start + i
                assert_false(pos in occupied)
                occupied.add(pos)
            var view = pool.view(key)
            assert_equal(len(view), 3 * count)
            for i in range(len(view)):
                assert_equal(view[i], 0)
                view[i] = UInt8(step + i)
            live[len(keys)] = step
            offsets.append(len(keys))
            keys.append(key^)
        else:
            var id = offsets.pop(Int((seed >> 23) % UInt64(len(offsets))))
            ref key = keys[id]
            var block = key._block._slot
            var original = live.pop(id)
            var input = pool.view(key)
            for i in range(len(input)):
                assert_equal(input[i], UInt8(original + i))
            for i in range(key.slots()):
                occupied.remove(block * slots + key._start + i)
            pool.release(key)
            assert_false(pool.contains(key))
            with assert_raises[PoolError]():
                pool.release(key)
        if step % 29 == 0:
            var current = Set[Int]()
            for pos in occupied:
                current.add(pos // slots)
            assert_equal(pool.release_empty(), len(blocks) - len(current))
            blocks = current^
        assert_equal(len(pool), len(occupied))
        assert_equal(pool.allocations(), len(live))
        assert_equal(pool.block_count(), len(blocks))
        assert_equal(pool.capacity(), slots * len(blocks))
        if step % 101 == 0:
            for i in range(len(keys)):
                assert_equal(pool.contains(keys[i]), i in live)


def test_full_word_and_reuse() raises:
    var p = ChunkPool[1]()
    var full = p.acquire(64)
    assert_equal(len(p), 64)
    var second = p.acquire()
    assert_equal(p.block_count(), 2)
    p.release(full)
    assert_equal(p.release_empty(), 1)
    var span = p.acquire(63)
    assert_equal(p.block_count(), 1)
    assert_false(p.contains(full))
    assert_true(p.contains(second))
    assert_true(p.contains(span))
    var more = p.acquire(64)
    assert_true(more != full)
    p.release(more)
    p.release(span)
    p.release(second)
    assert_equal(p.release_empty(), 2)
    assert_equal(p.release_empty(), 0)


def test_foreign_invalid_and_moves() raises:
    var a = ChunkPool[8, 1]()
    var b = ChunkPool[8, 1]()
    for k in [Int.min, -1, 0, 2, Int.max]:
        with assert_raises[PoolError]():
            _ = a.acquire(k)
    assert_equal(a.capacity(), 0)
    var x = a.acquire()
    var y = b.acquire()
    a.view(x)[2] = 217
    var moved = a^
    assert_true(moved.contains(x))
    assert_equal(moved.view(x)[2], 217)
    with assert_raises[PoolError]():
        _ = moved.view(y)
    with assert_raises[PoolError]():
        moved.release(y)
    moved.release(x)
    with assert_raises[PoolError]():
        _ = moved.view(x)
    var reused = moved.acquire()
    assert_true(x != reused)
    assert_equal(moved.view(reused)[2], 0)


def test_altered_length_cannot_release_another_live_run() raises:
    var pool = ChunkPool[3, 4]()
    var a = pool.acquire(2)
    var b = pool.acquire()
    var wrong = a.copy()
    wrong._count = 3
    with assert_raises[PoolError]():
        pool.release(wrong)
    assert_true(pool.contains(a))
    assert_true(pool.contains(b))
    assert_equal(len(pool), 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
