"""Check both views before and after each two-key transaction."""
from std.testing import TestSuite, assert_equal, assert_false, assert_true
from std.memory import ArcPointer
from datastructures import BiMap
from bimap_model import collide, residue, Token, same, clash, token


def _trace[h: def(Int) thin -> UInt64]() raises:
    var b = BiMap[Int, Int, h, h]()
    var f = Dict[Int, Int]()
    var r = Dict[Int, Int]()
    assert_false(b.replace_pair(10, 20, 30))
    for k in range(31):
        _ = b.insert(k, 200 - k)
        f[k] = 200 - k
        r[200 - k] = k
    for i in range(4096):
        var old = (i * 17 + i // 23) % 47
        var left = (i * 7 + i // 11) % 47
        var right = 200 - (i * 13 + i // 5) % 47
        var ok = (
            old in f
            and (left not in f or left == old)
            and (right not in r or r[right] == old)
        )
        assert_equal(b.replace_pair(old, left, right), ok)
        if ok:
            _ = r.pop(f.pop(old))
            f[left] = right
            r[right] = left
        assert_equal(len(b), len(f))
        for key in f:
            assert_equal(b.right_for(key), f[key])
            assert_equal(b.left_for(f[key]), r[f[key]])
    for key in f:
        assert_equal(b.extract_right(f[key]).value(), (key, f[key]))


def _spread(k: Int) -> UInt64:
    return UInt64(k * 79)


def test_model() raises:
    _trace[_spread]()
    _trace[collide]()


def test_equivalence() raises:
    var b = BiMap[Int, Int, collide, collide, residue, residue]()
    _ = b.insert(1001, 2002)
    _ = b.insert(3003, 4004)
    assert_false(b.replace_pair(1, 9, 4))
    assert_false(b.replace_pair(1, 3, 7))
    assert_equal(b.left_for(2), 1001)
    assert_equal(b.right_for(1), 2002)
    assert_true(b.replace_pair(1, 5001, 6002))
    assert_equal(b.extract_right(2).value(), (5001, 6002))


def test_candidate_destruction() raises:
    var drops = ArcPointer(List[Int](length=8, fill=0))
    var moves = ArcPointer(0)
    var b = BiMap[Token, Token, clash, clash, same, same]()
    _ = b.insert(token(0, 0, drops, moves), token(1, 1, drops, moves))
    _ = b.insert(token(2, 2, drops, moves), token(3, 3, drops, moves))
    assert_false(
        b.replace_pair(
            Token(0, None), token(4, 4, drops, moves), token(3, 5, drops, moves)
        )
    )
    assert_true(
        b.replace_pair(
            Token(0, None), token(6, 6, drops, moves), token(7, 7, drops, moves)
        )
    )
    var expected: List[Int] = [1, 1, 0, 0, 1, 1, 0, 0]
    assert_equal(drops[], expected)
    assert_equal(b.right_for(Token(6, None)).id, 7)
    b.clear()
    assert_equal(drops[], List[Int](length=8, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
