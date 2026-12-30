from std.collections import Set
from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from datastructures import ChunkPool, PoolKey, PoolError
from datastructures.block_pool import _longest_run


def _check_lists[bytes: Int, slots: Int](pool: ChunkPool[bytes, slots]) raises:
    # Every block with free space is on exactly the list for its longest run.
    ref blocks = pool._pool
    var listed = 0
    for fit in range(1, slots + 1):
        var prev = -1
        var i = blocks.heads[fit]
        assert_equal((blocks.ready >> UInt64(fit - 1)) & 1, UInt64(i >= 0))
        while i >= 0:
            ref page = blocks.pages._slots[i].value.value()
            assert_equal(page.fit, fit)
            assert_equal(page.prev, prev)
            var best = 0
            var run = 0
            for bit in range(slots):
                run = run + 1 if (page.free >> UInt64(bit)) & 1 else 0
                best = max(best, run)
            assert_equal(best, fit)
            listed += 1
            prev = i
            i = page.next
    var open = 0
    for i in range(blocks.pages.slot_count()):
        if blocks.pages._slots[i].value:
            open += Int(blocks.pages._slots[i].value.value().free != 0)
    assert_equal(listed, open)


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
        _check_lists(pool)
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


def test_longest_run() raises:
    var state = UInt64(5)
    for i in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var word = state
        if i % 3 == 1:
            word |= state >> 7 | state << 9
        elif i % 3 == 2:
            word = UInt64.max << (state >> 58)
            word &= ~(UInt64(1) << ((state >> 40) & 63))
        var best = 0
        var run = 0
        for bit in range(64):
            run = run + 1 if (word >> UInt64(bit)) & 1 else 0
            best = max(best, run)
        assert_equal(_longest_run(word), best)
    assert_equal(_longest_run(0), 0)
    assert_equal(_longest_run(UInt64.max), 64)


def test_many_fragmented_blocks() raises:
    # Leave every block with free runs of at most three slots, then two
    # blocks with longer ones. Requests must find exactly those.
    var pool = ChunkPool[1, 8]()
    var keys = List[PoolKey]()
    for _ in range(300):
        keys.append(pool.acquire(3))
        keys.append(pool.acquire(4))
        keys.append(pool.acquire(1))
    assert_equal(pool.block_count(), 300)
    for block in range(300):
        pool.release(keys[3 * block])
    _check_lists(pool)
    pool.release(keys[3 * 17 + 1])
    pool.release(keys[3 * 230 + 2])
    pool.release(keys[3 * 230 + 1])
    _check_lists(pool)
    # The tightest fit wins: seven free slots before eight.
    var a = pool.acquire(5)
    assert_true(a._block == keys[3 * 17]._block)
    var b = pool.acquire(5)
    assert_true(b._block == keys[3 * 230]._block)
    assert_equal(pool.block_count(), 300)
    _ = pool.acquire(5)
    assert_equal(pool.block_count(), 301)
    for _ in range(300):
        _ = pool.acquire(3)
    assert_equal(pool.block_count(), 301)
    _check_lists(pool)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
