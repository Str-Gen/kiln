from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import FixedVectorView, VectorRead, vector_array


@fieldwise_init
struct UserPoint(VectorRead):
    comptime Element = Int
    comptime dimension = 3

    var x: Int
    var y: Int
    var z: Int

    def read(self, index: Int) raises -> Int:
        if index == 0:
            return self.x
        if index == 1:
            return self.y
        if index == 2:
            return self.z
        raise Error("coordinate out of bounds")


struct FailingVector(VectorRead):
    comptime Element = String
    comptime dimension = 2

    def __init__(out self):
        pass

    def read(self, index: Int) raises -> String:
        if index == 0:
            return "first"
        raise Error("unavailable coordinate")


def _sum[V: VectorRead](v: V) raises -> Int:
    comptime assert V.Element == Int
    var result = 0
    for i in range(V.dimension):
        result += rebind[Int](v.read(i))
    return result


def test_mutable_alias() raises:
    var data: Array[Int, 3] = [1, 2, 3]
    var view = FixedVectorView(data)
    assert_equal(len(view), 3)
    assert_equal(view.read(1), 2)
    view[1] = 9
    assert_equal(view.read(1), 9)
    var alias_view = view
    alias_view[2] = 12
    assert_equal(view.read(2), 12)
    assert_equal(_sum(view), 22)
    var snapshot = vector_array(view)
    view[0] = 7
    assert_equal(snapshot[0], 1)
    with assert_raises():
        _ = view.read(-1)
    with assert_raises():
        _ = view.read(3)
    assert_equal(data[0], 7)
    assert_equal(data[1], 9)
    assert_equal(data[2], 12)


def _borrow_immutable(data: Array[String, 2]) raises:
    var view = FixedVectorView(data)
    assert_equal(view.read(0), "first")
    assert_equal(view.read(1), "second")
    var snapshot = vector_array(view)
    assert_equal(snapshot[0], "first")


def test_custom_and_immutable() raises:
    var values: Array[String, 2] = ["first", "second"]
    _borrow_immutable(values)
    var user = UserPoint(4, -2, 11)
    assert_equal(_sum(user), 13)
    var snapshot = vector_array(user)
    assert_equal(snapshot[0], 4)
    assert_equal(snapshot[1], -2)
    assert_equal(snapshot[2], 11)
    with assert_raises():
        _ = vector_array(FailingVector())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
