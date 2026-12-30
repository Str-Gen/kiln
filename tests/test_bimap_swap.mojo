"""Compare exchanges to two independent dictionaries."""
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from std.memory import ArcPointer
from datastructures import BiMap
from bimap_model import collide, residue, Token, same, clash, token


def _spread(i: Int) -> UInt64:
    return UInt64(i * 59)


def _trace[h: def(Int) thin -> UInt64]() raises:
    var b = BiMap[Int, Int, h, h]()
    var f = Dict[Int, Int]()
    var r = Dict[Int, Int]()
    assert_false(b.swap_partners(0, 0))
    for k in range(33):
        _ = b.insert(k, 501 - k)
        f[k] = 501 - k
        r[501 - k] = k
    for a in range(34):
        for c in range(34):
            var ok = a in f and c in f
            assert_equal(b.swap_partners(a, c), ok)
            if ok:
                var t = f[a]
                f[a] = f[c]
                f[c] = t
                r[f[a]] = a
                r[f[c]] = c
            for key in f:
                assert_equal(b.right_for(key), f[key])
                assert_equal(b.left_for(f[key]), r[f[key]])
    for key in f:
        assert_equal(b.extract_right(f[key]).value(), (key, f[key]))


def test_every_position() raises:
    _trace[collide]()
    _trace[_spread]()


def test_equivalence() raises:
    var b = BiMap[Int, Int, collide, collide, residue, residue]()
    _ = b.insert(1001, 2002)
    _ = b.insert(3003, 4004)
    assert_true(b.swap_partners(1, 2001))
    assert_true(b.swap_partners(1, 3))
    assert_equal(b.extract_right(2).value(), (3003, 2002))
    assert_equal(b.extract_left(1).value(), (1001, 4004))


def test_distinct_owners() raises:
    var drops = ArcPointer(List[Int](length=18, fill=0))
    var moves = ArcPointer(0)
    var b = BiMap[Token, Token, clash, clash, same, same]()
    for i in range(9):
        _ = b.insert(
            token(i, i, drops, moves), token(9 + i, 9 + i, drops, moves)
        )
    for k in range(1, 9):
        assert_true(b.swap_partners(Token(0, None), Token(k, None)))
        assert_equal(b.left_for(Token(9 + k, None)).id, 0)
        assert_equal(b.right_for(Token(k, None)).id, k + 8)
    assert_equal(drops[], List[Int](length=18, fill=0))
    b.clear()
    assert_equal(drops[], List[Int](length=18, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
