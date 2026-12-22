from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import OrderedIndex


def test_order() raises:
    var m = OrderedIndex[Int, Int]()
    var order = List[Int]()
    var model = Dict[Int, Int]()
    var seed = UInt64(41)
    for i in range(4000):
        seed = seed * 6364136223846793005 + 1442695040888963407
        var k = Int((seed >> 32) % 79)
        var op = Int(seed % 5)
        if op < 2:
            assert_equal(m.insert(k, i), k not in model)
            if k not in model:
                model[k] = i
                order.append(k)
        elif k in model:
            var h = m.handle(k)
            var j = 0
            while order[j] != k:
                j += 1
            _ = order.pop(j)
            if op == 2:
                m.to_front(h)
                m.to_front(h)
                order.insert(0, k)
            elif op == 3:
                m.to_back(h)
                order.append(k)
            else:
                assert_true(m.remove(k))
                _ = model.pop(k)
                with assert_raises():
                    m.to_front(h)
        else:
            assert_false(m.remove(k))
            with assert_raises():
                _ = m.handle(k)
        assert_equal(m.keys(), order)
        for key in order:
            assert_equal(m.get(key).value(), model[key])
    var other = OrderedIndex[Int, Int]()
    _ = other.insert(0, 0)
    with assert_raises():
        m.to_back(other.handle(0))
    assert_equal(m.keys(), order)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
