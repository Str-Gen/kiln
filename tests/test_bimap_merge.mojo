"""Independent forward and inverse tables, with collisions and owner probes."""
from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import BiMap
from bimap_model import collide, residue, Token, same, clash, token


def _spread(i: Int) -> UInt64:
    return UInt64(i * 59)


def _trace[h: def(Int) thin -> UInt64]() raises:
    for n in [0, 1, 7, 8, 9, 65, 257]:
        for shift in range(5):
            var a = BiMap[Int, Int, h, h]()
            var b = BiMap[Int, Int, h, h]()
            var f = Dict[Int, Int]()
            var r = Dict[Int, Int]()
            var rejects = Dict[Int, Int]()
            for i in range(n):
                if (i + shift) % 5 == 0:
                    _ = a.insert(i, (i + shift) % n)
                    f[i] = (i + shift) % n
                    r[(i + shift) % n] = i
            for i in range(n):
                var y = n - 1 - i
                _ = b.insert(i, y)
                if i in f or y in r:
                    rejects[i] = y
                else:
                    f[i] = y
                    r[y] = i
            assert_equal(a.merge(b), n - len(rejects))
            assert_equal(a.merge(b), 0)
            assert_equal(len(a), len(f))
            assert_equal(len(b), len(rejects))
            for key in f:
                assert_equal(a.right_for(key), f[key])
                assert_equal(a.left_for(f[key]), r[f[key]])
            for key in rejects:
                assert_equal(b.right_for(key), rejects[key])
                assert_equal(b.left_for(rejects[key]), key)
            a.clear()
            assert_equal(a.merge(b), len(rejects))
            assert_equal(len(b), 0)
            for key in rejects:
                assert_equal(a.extract_left(key).value(), (key, rejects[key]))


def test_merge() raises:
    _trace[collide]()
    _trace[_spread]()


def test_equivalence() raises:
    comptime B = BiMap[Int, Int, collide, collide, residue, residue]
    var a = B()
    var b = B()
    _ = a.insert(1001, 1002)
    _ = b.insert(2001, 2003)
    _ = b.insert(2004, 2002)
    _ = b.insert(2005, 2006)
    assert_equal(a.merge(b), 1)
    assert_equal(a.extract_left(5).value(), (2005, 2006))
    assert_equal(a.extract_left(1).value(), (1001, 1002))
    assert_equal(b.extract_right(3).value(), (2001, 2003))
    assert_equal(b.extract_right(2).value(), (2004, 2002))


def test_transfer() raises:
    var drops = ArcPointer(List[Int](length=68, fill=0))
    var moves = ArcPointer(0)
    comptime B = BiMap[Token, Token, clash, clash, same, same]
    var a = B()
    var b = B()
    _ = a.insert(token(11, 66, drops, moves), token(200, 67, drops, moves))
    for k in range(33):
        _ = b.insert(
            token(k, 2 * k, drops, moves),
            token(100 + k, 2 * k + 1, drops, moves),
        )
    assert_equal(a.merge(b), 32)
    assert_equal(drops[], List[Int](length=68, fill=0))
    b.clear()
    for i in range(68):
        assert_equal(drops[][i], Int(i == 22 or i == 23))
    a.clear()
    assert_equal(drops[], List[Int](length=68, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
