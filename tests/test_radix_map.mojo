from std.testing import (
    TestSuite,
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
)
from std.memory import ArcPointer
from std.memory.arc_pointer import WeakPointer
from datastructures import ByteTrie, RadixMap


def _audit[T: Copyable & Deinitable](t: RadixMap[T]) raises:
    var seen = List[Bool](length=len(t._nodes), fill=False)
    var pending: List[Int] = [0]
    var live = 0
    var keys = 0
    assert_equal(t._nodes[0].parent, -1)
    assert_equal(t._nodes[0].sibling, -1)
    assert_equal(len(t._nodes[0].label), 0)
    while len(pending):
        var i = pending.pop()
        assert_false(seen[i])
        seen[i] = True
        live += 1
        ref p = t._nodes[i]
        var prev = -1
        var degree = 0
        var j = p.child
        while j != -1:
            assert_true(j > 0 and j < len(seen))
            ref child = t._nodes[j]
            assert_equal(child.parent, i)
            assert_true(len(child.label) > 0)
            assert_true(len(child.label._buffer) <= 4 * len(child.label) + 16)
            assert_true(Int(child.label[0]) > prev)
            prev = Int(child.label[0])
            degree += 1
            pending.append(j)
            j = child.sibling
        if p.value:
            keys += 1
        else:
            assert_true(i == 0 or degree >= 2)
    assert_equal(keys, len(t))
    assert_true(live <= 1 + 2 * keys)
    var free = t._free
    while free != -1:
        assert_true(free > 0 and free < len(seen))
        assert_false(seen[free])
        seen[free] = True
        ref dead = t._nodes[free]
        assert_false(Bool(dead.value))
        assert_equal(len(dead.label), 0)
        assert_equal(dead.parent, -1)
        assert_equal(dead.child, -1)
        free = dead.sibling
    for v in seen:
        assert_true(v)


def _less(a: List[UInt8], b: List[UInt8]) -> Bool:
    for i in range(min(len(a), len(b))):
        if a[i] != b[i]:
            return a[i] < b[i]
    return len(a) < len(b)


def _check_order(
    t: RadixMap[Int], keys: List[List[UInt8]], probe: List[UInt8]
) raises:
    # Scan all stored keys without assuming that they are sorted.
    var before = -1
    var after = -1
    for i in range(len(keys)):
        if _less(keys[i], probe):
            if before == -1 or _less(keys[before], keys[i]):
                before = i
        elif _less(probe, keys[i]):
            if after == -1 or _less(keys[i], keys[after]):
                after = i
    var found = t.predecessor(probe)
    assert_equal(Bool(found), before != -1)
    if found:
        assert_equal(found.value().key, keys[before])
        assert_equal(found.value().value, t.get(keys[before]).value())
    found = t.successor(probe)
    assert_equal(Bool(found), after != -1)
    if found:
        assert_equal(found.value().key, keys[after])
        assert_equal(found.value().value, t.get(keys[after]).value())


def _check(t: RadixMap[Int], plain: ByteTrie[Int], k: List[UInt8]) raises:
    assert_equal(len(t), len(plain))
    assert_equal(t.get(k), plain.get(k))
    assert_equal(k in t, k in plain)
    assert_equal(t.longest_prefix_length(k), plain.longest_prefix_length(k))
    assert_equal(t.keys_with_prefix(k), plain.keys_with_prefix(k))
    var keys = plain.keys_with_prefix([])
    _check_order(t, keys, k)
    if not len(keys):
        with assert_raises():
            _ = t.minimum()
        with assert_raises():
            _ = t.maximum()
        return
    assert_equal(t.minimum().key, keys[0])
    assert_equal(t.maximum().key, keys[len(keys) - 1])
    assert_equal(t.maximum().value, t.get(keys[len(keys) - 1]).value())


def test_all_small_insertion_orders_and_edge_splits() raises:
    var keys: List[List[UInt8]] = [
        [],
        [1, 2, 3, 4],
        [1, 2, 3, 5],
        [1, 2],
        [1, 0],
        [2],
    ]
    for rank in range(720):
        var t = RadixMap[Int]()
        var plain = ByteTrie[Int]()
        var pending: List[Int] = [0, 1, 2, 3, 4, 5]
        var order = List[Int]()
        var code = rank
        while len(pending):
            var k = code % len(pending)
            code //= len(pending)
            var i = pending.pop(k)
            order.append(i)
            assert_true(t.insert(keys[i], i))
            assert_true(plain.insert(keys[i], i))
            assert_false(t.insert(keys[i], 9999))
            _audit(t)
            _check(t, plain, keys[i])
            _check(t, plain, [1, 2, 3])
        for i in order:
            assert_true(t.erase(keys[i]))
            assert_true(plain.erase(keys[i]))
            assert_false(t.erase(keys[i]))
            _audit(t)
            _check(t, plain, [])
            _check(t, plain, keys[i])


def test_seeded_mutation_stream_against_uncompressed_trie() raises:
    var t = RadixMap[Int]()
    var plain = ByteTrie[Int]()
    var seed = UInt64(8101)
    var keys = List[List[UInt8]]()
    for _ in range(256):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32)
        var k = List[UInt8]()
        for j in range((x >> 26) % 13):
            k.append(UInt8((x >> (j * 2)) & 3))
        keys.append(k^)
    for i in range(4096):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32)
        ref k = keys[x % len(keys)]
        if (x >> 8) % 2:
            assert_equal(t.insert(Span(k), i), plain.insert(k, i))
        else:
            assert_equal(t.erase(Span(k)), plain.erase(k))
        _audit(t)
        _check(t, plain, k)
        var p = (x >> 10) % (len(k) + 1)
        assert_equal(t.keys_with_prefix(k[:p]), plain.keys_with_prefix(k[:p]))
        if i % 64 == 0:
            _check(t, plain, [])
            for probe in keys:
                assert_equal(t.get(probe), plain.get(probe))
                assert_equal(
                    t.longest_prefix_length(probe),
                    plain.longest_prefix_length(probe),
                )


def test_neighbors_of_absent_keys_and_textbook_names() raises:
    var state = UInt64(4077)
    for size in [0, 1, 2, 3, 20, 200]:
        var t = RadixMap[Int]()
        var keys = List[List[UInt8]]()
        for step in range(size + 500):
            state = state * 6364136223846793005 + 1442695040888963407
            var x = Int(state >> 33)
            var k = List[UInt8]()
            # Long runs of equal bytes make labels of several bytes.
            for j in range(x % 6):
                var byte = UInt8((x >> (8 + 2 * j)) & 3)
                for _ in range(1 + (x >> (4 + j)) % 2):
                    k.append(byte * 85)
            if step < size:
                if t.insert(Span(k), step):
                    keys.append(k.copy())
            else:
                _check_order(t, keys, k)
        for k in keys:
            _check_order(t, keys, k)
            assert_equal(t.search(k), t.get(k))
            assert_equal(t.search(Span(k)), t.get(k))
        if len(keys):
            var probe = keys.pop()
            assert_true(t.delete(Span(probe)))
            assert_false(t.delete(probe))
            _check_order(t, keys, probe)
            _audit(t)


def test_long_and_high_fanout_paths_reuse_slots() raises:
    var t = RadixMap[Int]()
    var a = List[UInt8](length=65537, fill=0)
    a[65536] = 255
    assert_true(t.insert(a, 99))
    assert_equal(len(t._nodes), 2)
    for _ in range(3):
        for i in range(256):
            assert_true(t.insert([0, UInt8(i)], i))
        _audit(t)
        assert_equal(len(t._nodes), 259)
        assert_equal(len(t.keys_with_prefix([0])), 257)
        assert_equal(t.keys_with_prefix(a[:65536])[0], a)
        assert_equal(t.longest_prefix_length(a[:65536]).value(), 2)
        for i in range(256):
            assert_true(t.erase([0, UInt8(i)]))
        _audit(t)
        assert_equal(List(t._nodes[t._nodes[0].child].label.bytes()), a)
    assert_equal(t.get(a).value(), 99)
    t.clear()
    _audit(t)
    assert_equal(len(t._nodes), 1)


def test_short_keys_split_and_merge_a_long_edge() raises:
    var t = RadixMap[Int]()
    var plain = ByteTrie[Int]()
    var state = UInt64(33)
    var a = List[UInt8](capacity=3000)
    for _ in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        a.append(UInt8(state >> 62))
    assert_true(t.insert(a, -1))
    assert_true(plain.insert(a, -1))
    for step in range(6000):
        state = state * 6364136223846793005 + 1442695040888963407
        # Favor cuts near the front, then near the end, then anywhere.
        var phase = step // 200 % 3
        var cut = Int(state >> 33) % (3000 if phase == 2 else 40)
        if phase == 1:
            cut = 2999 - cut
        var k = List(a[:cut])
        if state >> 32 & 1:
            k.append(a[cut] ^ 1)
        if state >> 31 & 1:
            assert_equal(t.insert(k, step), plain.insert(k, step))
        else:
            assert_equal(t.erase(k), plain.erase(k))
        assert_equal(t.get(k), plain.get(k))
        assert_equal(t.get(a).value(), -1)
        if step % 50 == 0:
            _audit(t)
            _check(t, plain, List(a[:20]))
            assert_equal(t.keys_with_prefix([]), plain.keys_with_prefix([]))


def test_deep_terminal_chain_iterative_descent() raises:
    var t = RadixMap[Int]()
    var a = List[UInt8](length=2048, fill=255)
    for i in range(2049):
        assert_true(t.insert(a[:i], i))
    _audit(t)
    for i in range(1, 2048):
        assert_true(t.erase(a[:i]))
    _audit(t)
    assert_equal(len(t), 2)
    assert_equal(t.keys_with_prefix(a[:1])[0], a)
    assert_equal(t.longest_prefix_length(a[:2047]).value(), 0)
    assert_equal(t.get(a).value(), 2048)


def test_owned_key_views_nested_payload_and_detached_results() raises:
    var t = RadixMap[Optional[Int]]()
    var a: List[UInt8] = [99, 0, 255, 1, 77]
    assert_true(t.insert(a[1:4], Optional[Int]()))
    a.clear()
    var k: List[UInt8] = [0, 255, 1]
    assert_true(Span(k) in t)
    var value = t.get(k)
    assert_true(Bool(value))
    assert_false(Bool(value.value()))
    ref v = t.borrow_value(Span(k))
    v = 42
    var copy = t.copy()
    var keys = t.keys_with_prefix([])
    keys[0][0] = 200
    assert_true(t.erase(k))
    with assert_raises():
        _ = t.borrow_value(k)
    assert_equal(copy.borrow_value(k).value(), 42)
    assert_equal(copy.longest_prefix_length(Span(k)).value(), 3)
    _audit(t)
    _audit(copy)


def test_value_release_on_duplicate_collapse_and_clear() raises:
    var t = RadixMap[ArcPointer[Int]]()
    var payload = ArcPointer(42)
    var seen = WeakPointer[Int](downgrade=payload)
    assert_true(t.insert([1, 2, 3], payload.copy()))
    assert_true(t.insert([1, 2, 4], payload.copy()))
    assert_true(t.insert([1, 2], payload.copy()))
    assert_false(t.insert([1, 2], payload.copy()))
    assert_equal(seen.strong_count(), UInt64(4))
    assert_true(t.erase([1, 2]))
    assert_true(t.erase([1, 2, 3]))
    assert_equal(seen.strong_count(), UInt64(2))
    t.clear()
    assert_equal(seen.strong_count(), UInt64(1))
    assert_equal(payload.ptr()[], 42)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
