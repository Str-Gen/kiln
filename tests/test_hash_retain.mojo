from std.memory import ArcPointer
from std.testing import TestSuite, assert_true, assert_equal
from datastructures import HashMap


def _collide(k: Int) -> UInt64:
    return UInt64.max


def _normal(k: Int) -> UInt64:
    return hash(k)


def _all(k: Int, v: Int) -> Bool:
    return True


def _none(k: Int, v: Int) -> Bool:
    return False


def _exercise[hash_key: def(Int) thin -> UInt64, width: Int]() raises:
    comptime M = HashMap[Int, Int, hash_key, width]
    var expected = Dict[Int, Int]()
    var m = M()
    assert_equal(m.retain(_all), 0)
    m.reserve(8193)
    assert_equal(m.retain(_none), 0)
    assert_equal(m.capacity(), 0)
    var s = UInt64(1201)
    for batch in range(128):
        m.reserve(257 + batch)
        for _ in range(80):
            s = s * 6364136223846793005 + 1442695040888963407
            var k = Int((s >> 32) % 201)
            if (s >> 24) % 4 == 0:
                assert_equal(m.remove(k), k in expected)
                if k in expected:
                    _ = expected.pop(k)
            else:
                var v = Int(s >> 32) % 10007
                _ = m.insert(k, v)
                expected[k] = v
        var seen = ArcPointer(List[Int](length=201, fill=0))
        var cutoff = batch % 11

        def pred(k: Int, v: Int) {imm cutoff, imm seen} -> Bool:
            seen[][k] += 1
            return (k + v) % 10 < cutoff

        var snapshot = m.entries()
        var removed = m.retain(pred)
        var filtered = Dict[Int, Int]()
        for k in expected.keys():
            if (k + expected[k]) % 10 < cutoff:
                filtered[k] = expected[k]
        for k in range(201):
            assert_equal(seen[][k], Int(k in expected))
            assert_equal(k in m, k in filtered)
            if k in filtered:
                assert_equal(m.borrow_value(k), filtered[k])
        assert_equal(removed, len(expected) - len(filtered))
        assert_equal(len(snapshot), len(expected))
        for row in snapshot:
            assert_equal(expected[row.key], row.value)
        expected = filtered^
        var cap = 0 if len(m) == 0 else 8
        while cap // 2 < len(m):
            cap *= 2
        assert_equal(m.capacity(), cap)
        assert_equal(m.tombstones(), 0)
        var live = 0
        for i in range(cap):
            assert_equal(m._used(i), Bool(m._slots[i].entry))
            live += Int(m._used(i))
        assert_equal(live, len(expected))


def test_wrapped_and_normal_probes() raises:
    _exercise[_collide, 1]()
    _exercise[_normal, 1]()
    _exercise[_collide, 16]()
    _exercise[_normal, 16]()


def test_compact_when_everything_passes() raises:
    for n in range(130):
        var m = HashMap[Int, Int, _collide]()
        m.reserve(512)
        for i in range(2 * n):
            _ = m.insert(i, i)
        for i in range(n):
            assert_true(m.remove(i))
        assert_equal(m.tombstones(), n)
        assert_equal(m.retain(_all), 0)
        assert_equal(m.tombstones(), 0)
        for i in range(n, 2 * n):
            assert_equal(m.borrow_value(i), i)
        assert_equal(m.retain(_none), n)
        assert_equal(m.capacity(), 0)


@fieldwise_init
struct _Owner(Copyable, Movable):
    var id: Int
    var identity: ArcPointer[Int]
    var copies: ArcPointer[Int]
    var destroyed: ArcPointer[List[Int]]

    def __init__(out self, *, copy: Self):
        self.id = copy.id
        self.identity = ArcPointer(copy.identity[])
        self.copies = copy.copies
        self.copies[] += 1
        self.destroyed = copy.destroyed

    def __deinit__(deinit self):
        self.destroyed[][self.id] += 1


def _even(k: Int, v: _Owner) -> Bool:
    return k == v.id and k % 2 == 0


def _retained_identity_and_destruction[width: Int]() raises:
    var copies = ArcPointer(0)
    var dead = ArcPointer(List[Int](length=127, fill=0))
    var refs = List[ArcPointer[Int]]()
    var m = HashMap[Int, _Owner, _collide, width]()
    for k in range(127):
        refs.append(ArcPointer(k))
        _ = m.insert(k, _Owner(k, refs[k], copies, dead))
    assert_equal(m.retain(_even), 63)
    assert_equal(copies[], 0)
    for k in range(127):
        assert_equal(dead[][k], k % 2)
        if k % 2 == 0:
            refs[k][] += 1
            assert_equal(m.borrow_value(k).identity[], k + 1)
    m.clear()
    assert_equal(copies[], 0)
    assert_equal(dead[], List[Int](length=127, fill=1))


def test_retained_identity_and_destruction() raises:
    _retained_identity_and_destruction[1]()
    _retained_identity_and_destruction[16]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
