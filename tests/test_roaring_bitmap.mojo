"""Compressed set contracts against unpacked Boolean models."""
from std.bit import pop_count
from std.testing import assert_equal, assert_raises, assert_true, TestSuite
from datastructures import RoaringBitmap


def invariant(bits: RoaringBitmap) raises:
    var total = 0
    for i in range(len(bits._containers)):
        var c = bits._containers[i].copy()
        assert_true(c.count > 0)
        if i:
            assert_true(bits._containers[i - 1].key < c.key)
        if c.count <= 4096:
            assert_equal(len(c.words), 0)
            assert_equal(len(c.values), c.count)
            for j in range(1, len(c.values)):
                assert_true(c.values[j - 1] < c.values[j])
        else:
            assert_equal(len(c.values), 0)
            assert_equal(len(c.words), 1024)
            var count = 0
            for word in c.words:
                count += Int(pop_count(word))
            assert_equal(count, c.count)
        total += c.count
    assert_equal(total, len(bits))
    var values = bits.to_list()
    assert_equal(len(values), len(bits))
    for i in range(len(values)):
        assert_true(values[i] in bits)
        if i:
            assert_true(values[i - 1] < values[i])


def same(left: RoaringBitmap, right: RoaringBitmap) raises:
    assert_equal(left.to_list(), right.to_list())
    invariant(left)
    invariant(right)


def test_boundaries_and_ownership() raises:
    var bits = RoaringBitmap()
    assert_equal(len(bits), 0)
    assert_equal(UInt32(0) in bits, False)
    assert_equal(bits.remove(0), False)
    var keys: List[UInt32] = [
        4294967295,
        65536,
        65535,
        64,
        63,
        0,
        2147483648,
        4294901760,
    ]
    for key in keys:
        assert_equal(bits.insert(key), True)
        assert_equal(bits.insert(key), False)
    invariant(bits)
    var snapshot = bits.to_list()
    var copied = bits.copy()
    var empty = RoaringBitmap()
    same(bits | empty, bits)
    same(empty | bits, bits)
    same(bits & bits, bits)
    same(bits | bits, bits)
    same(bits & empty, empty)
    same(empty & bits, empty)
    for key in keys:
        assert_equal(bits.remove(key), True)
        assert_equal(bits.remove(key), False)
        invariant(bits)
    assert_equal(snapshot, copied.to_list())
    assert_equal(len(bits._containers), 0)
    copied.clear()
    same(copied, bits)
    var moved = bits^
    invariant(moved)


def test_promotion_demotion_and_full_container() raises:
    var bits = RoaringBitmap()
    for i in range(4096, -1, -1):
        _ = bits.insert(UInt32(i))
    invariant(bits)
    assert_equal(len(bits._containers[0].words), 1024)
    for _ in range(4):
        assert_equal(bits.remove(4096), True)
        invariant(bits)
        assert_equal(len(bits._containers[0].values), 4096)
        assert_equal(bits.insert(4096), True)
    for i in range(4097, 65536):
        _ = bits.insert(UInt32(i))
    invariant(bits)
    assert_equal(len(bits), 65536)
    var copied = bits.copy()
    _ = copied.remove(65535)
    assert_true(UInt32(65535) in bits)
    same(bits & bits, bits)
    for i in range(65536):
        assert_equal(bits.remove(UInt32(i)), True)
    invariant(bits)
    assert_equal(len(bits), 0)


def test_pair_matrix() raises:
    # Sparse, threshold, dense, disjoint, full, and mixed-key distributions.
    for left_kind in range(6):
        for right_kind in range(6):
            var left = RoaringBitmap()
            var right = RoaringBitmap()
            var lm = List[Bool](length=65536, fill=False)
            var rm = List[Bool](length=65536, fill=False)
            for i in range(65536):
                lm[i] = (
                    (left_kind == 0 and i % 1000 == 0)
                    or (left_kind == 1 and i < 4096)
                    or (left_kind == 2 and i % 2 == 0)
                    or (left_kind == 3 and i >= 61440)
                    or left_kind == 4
                )
                rm[i] = (
                    (right_kind == 0 and i % 997 == 0)
                    or (right_kind == 1 and i < 4096)
                    or (right_kind == 2 and i % 3 == 0)
                    or (right_kind == 3 and i >= 61440)
                    or right_kind == 4
                )
                if lm[i]:
                    _ = left.insert(UInt32(i))
                if rm[i]:
                    _ = right.insert(UInt32(i))
            _ = left.insert(4294967295)
            _ = right.insert(65536)
            var united = left.union(right)
            var common = left.intersection(right)
            var uc = 2
            var ic = 0
            for i in range(65536):
                var u = lm[i] or rm[i]
                var c = lm[i] and rm[i]
                assert_equal(UInt32(i) in united, u)
                assert_equal(UInt32(i) in common, c)
                uc += Int(u)
                ic += Int(c)
            assert_equal(len(united), uc)
            assert_equal(len(common), ic)
            assert_true(UInt32(4294967295) in united)
            assert_true(UInt32(65536) in united)
            same(united, right | left)
            same(common, right & left)
            invariant(left)
            invariant(right)
            united.clear()
            assert_true(UInt32(4294967295) in left)


def test_deterministic_updates() raises:
    var bits = RoaringBitmap()
    var model = List[Bool](length=8192, fill=False)
    var state = UInt64(20261004)
    var count = 0
    for step in range(30000):
        state = state * 6364136223846793005 + 1442695040888963407
        var index = Int((state >> 32) % 8192)
        # IDs occupy four widely separated containers.
        var key = UInt32(index % 2048) | (UInt32(index // 2048 * 21845) << 16)
        if state & 3:
            assert_equal(bits.insert(key), not model[index])
            count += Int(not model[index])
            model[index] = True
        else:
            assert_equal(bits.remove(key), model[index])
            count -= Int(model[index])
            model[index] = False
        assert_equal(len(bits), count)
        if step % 997 == 0:
            invariant(bits)
            for i in range(8192):
                var query = UInt32(i % 2048) | (UInt32(i // 2048 * 21845) << 16)
                assert_equal(query in bits, model[i])
    invariant(bits)


def test_dense_intersection_normalization_and_directory_growth() raises:
    var left = RoaringBitmap()
    var right = RoaringBitmap()
    for i in range(8192):
        _ = left.insert(UInt32(i))
        _ = right.insert(UInt32(i + 8192))
    var empty = RoaringBitmap()
    same(left & right, empty)
    for i in range(4096):
        _ = right.insert(UInt32(i))
    var common = left & right
    invariant(common)
    assert_equal(len(common), 4096)
    assert_equal(len(common._containers[0].words), 0)
    _ = right.insert(4096)
    common = left & right
    invariant(common)
    assert_equal(len(common), 4097)
    assert_equal(len(common._containers[0].words), 1024)
    var many = RoaringBitmap()
    for i in range(1023, -1, -1):
        _ = many.insert(UInt32(i) << 16)
    invariant(many)
    for i in range(0, 1024, 2):
        assert_equal(many.remove(UInt32(i) << 16), True)
    invariant(many)
    assert_equal(len(many), 512)
    for i in range(1024):
        assert_equal((UInt32(i) << 16) in many, i % 2 != 0)


def order_queries(bits: RoaringBitmap, probes: List[UInt32]) raises:
    # The ascending snapshot is the model. Scan it for every probe.
    var members = bits.to_list()
    var n = len(members)
    if n:
        assert_equal(bits.minimum(), members[0])
        assert_equal(bits.maximum(), members[n - 1])
    for probe in probes:
        var below = 0
        for x in members:
            below += Int(x < probe)
        var here = below < n and members[below] == probe
        assert_equal(bits.search(probe), here)
        assert_equal(bits.rank(probe), below)
        var before = bits.predecessor(probe)
        assert_equal(Bool(before), below > 0)
        if before:
            assert_equal(before.value(), members[below - 1])
        var at = below + Int(here)
        var after = bits.successor(probe)
        assert_equal(Bool(after), at < n)
        if after:
            assert_equal(after.value(), members[at])
    for i in range(0, n, 1 + n // 500):
        assert_equal(bits.select(i), members[i])
        assert_equal(bits.rank(members[i]), i)
    if n:
        assert_equal(bits.select(n - 1), members[n - 1])
    for k in [-1, n, Int.min, Int.max]:
        with assert_raises():
            _ = bits.select(k)


def test_order_queries() raises:
    var empty = RoaringBitmap()
    with assert_raises():
        _ = empty.minimum()
    with assert_raises():
        _ = empty.maximum()
    var edges: List[UInt32] = [
        0,
        1,
        63,
        64,
        65535,
        65536,
        65537,
        131071,
        131072,
        4294901759,
        4294901760,
        4294967294,
        4294967295,
    ]
    order_queries(empty, edges)
    var bits = RoaringBitmap()
    for x in edges:
        _ = bits.insert(x)
        order_queries(bits, edges)
    assert_true(bits.delete(0))
    assert_true(bits.delete(4294967295))
    order_queries(bits, edges)
    # Add dense containers around a sparse one, with gaps of whole words.
    var probes = edges.copy()
    var state = UInt64(8)
    for i in range(9000):
        _ = bits.insert(UInt32(3 * 65536 + 1000 + i * 5))
        _ = bits.insert(UInt32(9 * 65536 + i + 200 * (i // 100)))
        state = state * 6364136223846793005 + 1442695040888963407
        if i % 90 == 0:
            _ = bits.insert(UInt32(5 * 65536) + UInt32((state >> 32) % 65536))
            probes.append(UInt32((state >> 40) % (11 * 65536)))
    for key in range(2, 12):
        for low in [0, 999, 1000, 1001, 45995, 45996, 65535]:
            probes.append(UInt32(key * 65536 + low))
    invariant(bits)
    order_queries(bits, probes)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
