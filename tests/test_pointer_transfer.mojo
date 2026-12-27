from std.memory import OwnedPointer, Pointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import PointerVector, PointerContainerError


def verify(
    values: PointerVector[Int], model: List[Int], ptrs: List[Int]
) raises:
    assert_equal(len(values), len(model))
    for i in range(len(model)):
        assert_equal(values[i], model[i])
        assert_equal(Int(Pointer(to=values[i])), ptrs[model[i]])


def test_all_short_range_transfers() raises:
    for n in range(9):
        for m in range(6):
            for a in range(n + 1):
                for b in range(a, n + 1):
                    for at in range(m + 1):
                        var x = PointerVector[Int]()
                        var y = PointerVector[Int]()
                        var left = List[Int]()
                        var right = List[Int]()
                        var ptrs = List[Int]()
                        for i in range(n + m):
                            var p = OwnedPointer(i)
                            ptrs.append(Int(p.ptr()))
                            if i < n:
                                x.adopt(p^)
                                left.append(i)
                            else:
                                y.adopt(p^)
                                right.append(i)
                        y.transfer(at, x, a, b)
                        for i in range(b - a):
                            right.insert(at + i, left.pop(a))
                        verify(x, left, ptrs)
                        verify(y, right, ptrs)
                        x.transfer(a, y, at, at + b - a)
                        for i in range(b - a):
                            left.insert(a + i, right.pop(at))
                        verify(x, left, ptrs)
                        verify(y, right, ptrs)


def test_invalid_ranges_are_atomic() raises:
    var a = PointerVector[Int]()
    var b = PointerVector[Int]()
    a.adopt(OwnedPointer(6))
    b.adopt(OwnedPointer(3))
    for x in [-1, 2, Int.max]:
        with assert_raises[PointerContainerError]():
            a.transfer(x, b, 0, 1)
        with assert_raises[PointerContainerError]():
            a.transfer(0, b, x, 1)
        with assert_raises[PointerContainerError]():
            a.transfer(0, b, 0, x)
    with assert_raises[PointerContainerError]():
        a.transfer(0, b, 1, 0)
    assert_equal(len(a), 1)
    assert_equal(len(b), 1)
    assert_equal(a[0], 6)
    assert_equal(b[0], 3)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
