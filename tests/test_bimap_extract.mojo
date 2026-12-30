"""Both extract directions, chain relocation, stored representatives and drops."""
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_false
from datastructures import BiMap
from bimap_model import collide, residue, Token, same, clash, token


def test_relocation() raises:
    var b = BiMap[Int, Int, collide, collide]()
    var f = Dict[Int, Int]()
    var r = Dict[Int, Int]()
    for n in [0, 1, 7, 8, 9, 16, 65, 257]:
        for i in range(n):
            _ = b.insert(i, 500 - i)
            f[i] = 500 - i
            r[500 - i] = i
        for i in range(n):
            var left = (i * 19) % n
            var right = 500 - left
            var result: Optional[Tuple[Int, Int]]
            if i % 2:
                result = b.extract_right(right)
            else:
                result = b.extract_left(left)
            assert_equal(result.value(), (r.pop(right), f.pop(left)))
            assert_equal(len(b), len(f))
            assert_false(b.extract_left(left))
            assert_false(b.extract_right(right))
            for k in f:
                assert_equal(b.right_for(k), f[k])
                assert_equal(b.left_for(f[k]), r[f[k]])
        assert_equal(len(b), 0)
        assert_false(b.extract_right(1))


def test_true_representatives() raises:
    var b = BiMap[Int, Int, collide, collide, residue, residue]()
    _ = b.insert(1001, 2002)
    _ = b.insert(3003, 4004)
    assert_equal(b.extract_right(2).value(), (1001, 2002))
    assert_equal(b.extract_left(3).value(), (3003, 4004))
    var names = BiMap[String, Int]()
    _ = names.insert("room", 7)
    assert_equal(names.extract_right(7).value()[0], String("room"))


def test_transfer_both_fields() raises:
    var drops = ArcPointer(List[Int](length=66, fill=0))
    var moves = ArcPointer(0)
    var b = BiMap[Token, Token, clash, clash, same, same]()
    for i in range(33):
        _ = b.insert(
            token(i, 2 * i, drops, moves),
            token(100 + i, 2 * i + 1, drops, moves),
        )
    var row = b.extract_right(Token(101, None))
    b.clear()
    for i in range(66):
        assert_equal(drops[][i], Int(i != 2 and i != 3))
    assert_equal(row.value()[0].id, 1)
    assert_equal(row.value()[1].id, 101)
    _ = row^
    for i in range(66):
        assert_equal(drops[][i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
