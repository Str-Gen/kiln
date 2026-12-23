from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.memory import ArcPointer
from std.memory.arc_pointer import WeakPointer
from datastructures import RadixMap, approximate_keys


def _distance(a: List[UInt8], b: List[UInt8]) -> Int:
    var width = len(b) + 1
    var costs = List[Int](length=(len(a) + 1) * width, fill=0)
    for i in range(len(a) + 1):
        for j in range(len(b) + 1):
            var p = i * width + j
            if i == 0 or j == 0:
                costs[p] = i + j
            elif a[i - 1] == b[j - 1]:
                costs[p] = costs[p - width - 1]
            else:
                costs[p] = 1 + min(
                    costs[p - 1], min(costs[p - width], costs[p - width - 1])
                )
    return costs[len(costs) - 1]


def _check(t: RadixMap[Int], query: List[UInt8], k: Int) raises:
    var result = approximate_keys(t, query, k)
    var position = 0
    for key in t.keys_with_prefix([]):
        var want = _distance(key, query)
        if want <= k:
            assert_true(position < len(result.matches))
            assert_equal(result.matches[position].key, key)
            assert_equal(result.matches[position].distance, want)
            position += 1
    assert_equal(position, len(result.matches))


def test_every_binary_pair_and_threshold() raises:
    var t = RadixMap[Int]()
    var keys = List[List[UInt8]]()
    for length in range(7):
        for mask in range(1 << length):
            var k = List[UInt8]()
            for j in range(length):
                k.append(UInt8((mask >> j) & 1))
            _ = t.insert(k, mask)
            keys.append(k^)
    for k in keys:
        for bound in range(8):
            _check(t, k, bound)
        _check(t, k, Int.max)


def test_compressed_random_labels_and_ties() raises:
    var t = RadixMap[Int]()
    var seed = UInt64(8301)
    for i in range(512):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var x = Int(seed >> 32)
        var k = List[UInt8]()
        for j in range((x >> 12) % 16):
            k.append(UInt8((x >> (j * 2)) % 4 * 85))
        if i % 7:
            _ = t.insert(k, i)
        else:
            _ = t.erase(k)
        _check(t, k, (x >> 25) % 9)
        if i % 16 == 0:
            _check(t, [], Int.max)
            _check(t, [255, 0, 255], 1)


def test_sparse_band_and_early_pruning() raises:
    var t = RadixMap[Int]()
    var long = List[UInt8](length=65537, fill=10)
    _ = t.insert(long, 1)
    var result = approximate_keys(t, [255], 1)
    assert_equal(len(result.matches), 0)
    assert_equal(result.visited_bytes, 2)
    assert_equal(result.pruned_subtrees, 1)
    long[32768] = 0
    result = approximate_keys(t, long, 1)
    assert_equal(len(result.matches), 1)
    assert_equal(result.matches[0].distance, 1)
    assert_equal(result.matches[0].key[32768], UInt8(10))
    assert_equal(result.visited_bytes, len(long))
    assert_equal(result.pruned_subtrees, 0)
    for i in range(256):
        _ = t.insert([UInt8(i), 0, 1], i)
    var exact = approximate_keys(t, [10, 0, 1], 0)
    assert_equal(len(exact.matches), 1)
    assert_equal(exact.matches[0].key, [10, 0, 1])
    assert_equal(exact.pruned_subtrees, 256)
    assert_true(exact.visited_bytes < 260)


def test_empty_transposition_invalid_and_detached() raises:
    var t = RadixMap[Int]()
    _check(t, [], 0)
    for k in [Int.min, -1]:
        with assert_raises():
            _ = approximate_keys(t, [], k)
    _ = t.insert([], 0)
    _ = t.insert([2, 1], 1)
    _check(t, [], 2)
    var q: List[UInt8] = [99, 1, 2, 99]
    assert_equal(len(approximate_keys(t, q[1:3], 1).matches), 0)
    var both = approximate_keys(t, q[1:3], 2)
    t.clear()
    q.clear()
    assert_equal(len(both.matches), 2)
    assert_equal(len(both.matches[0].key), 0)
    assert_equal(both.matches[1].distance, 2)
    assert_equal(both.matches[1].key, [2, 1])


def test_no_payload_copies_or_retention() raises:
    var t = RadixMap[ArcPointer[Int]]()
    var payload = ArcPointer(42)
    var observer = WeakPointer[Int](downgrade=payload)
    _ = t.insert([0], payload.copy())
    _ = t.insert([], payload.copy())
    var result = approximate_keys(t, [], Int.max)
    assert_equal(observer.strong_count(), UInt64(3))
    t.clear()
    assert_equal(observer.strong_count(), UInt64(1))
    assert_equal(len(result.matches), 2)
    assert_equal(payload.ptr()[], 42)


def test_deep_terminal_rows_are_independent() raises:
    var t = RadixMap[Int]()
    var a = List[UInt8](length=2048, fill=5)
    for i in range(len(a) + 1):
        _ = t.insert(a[:i], i)
    var result = approximate_keys(t, a[:2047], 1)
    assert_equal(len(result.matches), 3)
    for i in range(3):
        assert_equal(len(result.matches[i].key), 2046 + i)
        assert_equal(result.matches[i].distance, abs(1 - i))
    assert_equal(result.visited_bytes, len(a))
    assert_equal(result.pruned_subtrees, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
