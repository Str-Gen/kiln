"""Block routing, repeated addresses, false positives and custom keys."""

from std.collections import Set
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    BlockedBloomFilter,
    BloomHash,
    UInt64BloomHash,
    BloomHashOf,
)


def _high(a: UInt64, b: UInt64) -> UInt64:
    # Independent multiplication in base 2^32.
    var mask = UInt64(0xFFFFFFFF)
    var a1 = a >> 32
    var a0 = a & mask
    var b1 = b >> 32
    var b0 = b & mask
    var lo = a0 * b0
    var u = a1 * b0 + (lo >> 32)
    var v = a0 * b1 + (u & mask)
    return a1 * b1 + (u >> 32) + (v >> 32)


def _position(
    key: UInt64, seed: UInt64, blocks: Int, k: Int
) -> Tuple[Int, UInt64]:
    var x = key ^ seed
    var c = UInt64(0x9E3779B97F4A7C15)
    var h = ((x * c) ^ _high(x, c)) | 1
    var i = Int(_high(h, UInt64(blocks)))
    var z = h * 0xF1357AEA2E62A9C5
    var word = UInt64(0)
    for _ in range(k):
        z = z // 64
        word |= UInt64(1) << (z % 64)
    return i, word


def _keys(n: Int, seed: UInt64) -> List[UInt64]:
    var x = seed
    var result = List[UInt64]()
    for i in range(n):
        x = x * 6364136223846793005 + 1442695040888963407
        result.append(x if i % 7 else UInt64(3))
    return result^


def _trace[k: Int](bits: Int, n: Int) raises:
    var seed = UInt64(0x76543210FEDCBA98)
    var scalar = BlockedBloomFilter[UInt64BloomHash, k](bits, seed)
    var count = (bits + 63) // 64
    var words = List[UInt64](length=count, fill=0)
    var exact = Set[UInt64]()
    var values = _keys(n + 3, seed)
    var queries = _keys(n + 129, seed + 7)
    assert_equal(scalar.capacity(), count * 64)
    assert_equal(scalar.occupied(), 0)
    for i in range(n):
        var key = values[i + 1]
        if i < 3:
            assert_equal(scalar.blocks(), words)
        scalar.insert(key)
        exact.add(key)
        var (index, mask) = _position(key, seed, count, k)
        words[index] |= mask
        assert_true(scalar.may_contain(key))
        queries[2 + i] = key if i % 2 else queries[2 + i]
    assert_equal(scalar.blocks(), words)
    var hits = 0
    var false_positives = 0
    var expected = List[Bool]()
    for j in range(len(queries) - 2):
        var x = queries[j + 2]
        var (index, mask) = _position(x, seed, count, k)
        var positive = (words[index] & mask) == mask
        expected.append(positive)
        assert_equal(scalar.may_contain(x), positive)
        if x in exact:
            assert_true(positive)
            hits += 1
        elif positive:
            false_positives += 1
    comptime for w in [1, 2, 4, 8, 16]:
        var bulk = BlockedBloomFilter[UInt64BloomHash, k](bits, seed)
        bulk.insert_many[w](values[1 : 1 + n])
        assert_equal(bulk.blocks(), words)
        bulk.insert_many[w](values[1 : 1 + n])
        assert_equal(bulk.blocks(), words)
        assert_equal(bulk.occupied[w](), scalar.occupied())
        var q = bulk.may_contain_many[w](queries[2:])
        assert_equal(len(q), len(expected))
        assert_equal(q.count(), hits + false_positives)
        for i in range(len(expected)):
            assert_equal(q.test(i), expected[i])
        var inserted = bulk.may_contain_many[w](values[1 : 1 + n])
        assert_true(inserted.all())
        bulk.clear()
        assert_equal(bulk.occupied(), 0)
        assert_true(not bulk.may_contain_many[w](queries).any())


def test_independent_words_and_same_block_collisions() raises:
    comptime for k in [1, 4, 9]:
        for bits in [1, 63, 64, 65, 191, 1024, 3333]:
            for n in [0, 1, 7, 8, 15, 16, 17, 63, 64, 65, 521]:
                _trace[k](bits, n)


def test_empty_batches_and_capacity_validation() raises:
    var z = List[UInt64]()
    var f = BlockedBloomFilter(257)
    assert_equal(f.capacity(), 320)
    f.insert_many[4](z)
    assert_equal(len(f.may_contain_many[8](z)), 0)
    assert_true(not f.may_contain(0))
    for n in [-1, 0, Int.max]:
        with assert_raises():
            _ = BlockedBloomFilter(n)


@fieldwise_init
struct _Entry(Copyable, Movable):
    var id: UInt64
    var payload: String


struct _ById(BloomHash):
    comptime Key = _Entry

    @staticmethod
    def digest(key: _Entry) -> UInt64:
        return key.id


def test_custom_record_hash_and_stdlib_strings() raises:
    var rows = List[_Entry]()
    for i in range(35):
        rows.append(_Entry(UInt64(i), String(i)))
    var f = BlockedBloomFilter[_ById, 3](2049, 8)
    f.insert_many[8](rows)
    for i in range(len(rows)):
        assert_true(f.may_contain(_Entry(UInt64(i), "other")))
        assert_equal(rows[i].payload, String(i))
    var s = BlockedBloomFilter[BloomHashOf[String], 6](511)
    var words: List[String] = [
        "α",
        "alpha",
        "β",
        "red",
        "",
        "blue",
        "α",
        "green",
        "δ",
    ]
    s.insert_many[4](words)
    assert_true(s.may_contain_many[8](words).all())
    var x = s.copy()
    var blocks = x.blocks()
    s.clear()
    blocks[0] = 0
    assert_true(x.may_contain("red"))
    assert_true(not s.may_contain("red"))


def test_union_intersection_and_incompatible_seeds() raises:
    var x = BlockedBloomFilter(1021, 34)
    var y = BlockedBloomFilter(1024, 34)
    var keys = _keys(300, 934)
    x.insert_many[4](keys[:200])
    y.insert_many[8](keys[100:])
    var a = x.blocks()
    var b = y.blocks()
    comptime for w in [1, 2, 4, 8]:
        var merged = x.merged[w](y)
        var shared = x.intersected[w](y)
        assert_true(merged.may_contain_many[w](keys).all())
        assert_true(shared.may_contain_many[w](keys[100:200]).all())
        var u = merged.blocks()
        var v = shared.blocks()
        for i in range(len(a)):
            assert_equal(u[i], a[i] | b[i])
            assert_equal(v[i], a[i] & b[i])
        assert_equal(x.merged[w](x).blocks(), a)
        assert_equal(x.intersected[w](x).blocks(), a)
    with assert_raises():
        _ = x.merged(BlockedBloomFilter(1024, 33))
    with assert_raises():
        _ = x.intersected(BlockedBloomFilter(1025, 34))
    assert_equal(x.blocks(), a)
    assert_equal(y.blocks(), b)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
