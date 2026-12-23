from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import ManyToOne


def test_groups() raises:
    var m = ManyToOne[Int, Int]()
    var order = List[Int]()
    var f = Dict[Int, Int]()
    for i in range(256):
        assert_true(m.insert(i, 0))
        order.append(i)
        f[i] = 0
    assert_equal(m.lefts(0), order)
    assert_false(m.replace(0, 1, 7))
    assert_false(m.insert(1, 9))
    assert_equal(m.lefts(0), order)
    var s = UInt64(41)
    for i in range(700):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int((s >> 12) % 300)
        var b = Int((s >> 24) % 300)
        var r = Int((s >> 36) % 9)
        if i % 3 == 0:
            assert_equal(m.insert(a, r), a not in f)
            if a not in f:
                order.append(a)
                f[a] = r
        elif i % 3 == 1:
            var ok = a in f and (a == b or b not in f)
            assert_equal(m.replace(a, b, r), ok)
            if ok:
                _ = f.pop(a)
                f[b] = r
                for j in range(len(order)):
                    if order[j] == a:
                        order[j] = b
        else:
            assert_equal(m.remove(a), a in f)
            if a in f:
                _ = f.pop(a)
                for j in range(len(order)):
                    if order[j] == a:
                        _ = order.pop(j)
                        break
        var reverse = Dict[Int, List[Int]]()
        var pairs = List[Tuple[Int, Int]]()
        for x in order:
            pairs.append((x, f[x]))
        for pair in pairs:
            var x = pair[0]
            var y = pair[1]
            assert_equal(m.right(x), y)
            if y not in reverse:
                reverse[y] = List[Int]()
            reverse[y].append(x)
        for k in range(9):
            if k in reverse:
                assert_equal(m.lefts(k), reverse[k])
            else:
                assert_equal(len(m.lefts(k)), 0)
        assert_equal(len(m), len(order))
    with assert_raises():
        _ = m.right(-1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
