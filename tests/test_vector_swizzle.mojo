from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import FixedVectorView, VectorRead, swizzle, assign_swizzle


@fieldwise_init
struct UserVector(VectorRead):
    comptime Element = Int
    comptime dimension = 3

    var failure: Bool

    def read(self, i: Int) raises -> Int:
        if i < 0 or i >= 3 or (self.failure and i == 1):
            raise Error("unavailable coordinate")
        return 2 * i + 1


def _permutation[a: Int, b: Int, c: Int]() raises:
    var data: Array[Int, 3] = [11, 22, 33]
    var view = FixedVectorView(data)
    var original = data.copy()
    var selected = swizzle[a, b, c](view)
    assert_equal(selected[0], original[a])
    assert_equal(selected[1], original[b])
    assert_equal(selected[2], original[c])
    assign_swizzle[a, b, c](view)
    assert_equal(view.read(0), original[a])
    assert_equal(view.read(1), original[b])
    assert_equal(view.read(2), original[c])


def test_all_three_component_selections() raises:
    comptime for a in range(3):
        comptime for b in range(3):
            comptime for c in range(3):
                _permutation[a, b, c]()


def test_custom_and_failure() raises:
    var user = UserVector(False)
    var selected = swizzle[2, 0, 0, 1](user)
    assert_equal(selected[0], 5)
    assert_equal(selected[1], 1)
    assert_equal(selected[2], 1)
    assert_equal(selected[3], 3)
    var data: Array[Int, 2] = [101, 102]
    var dest = FixedVectorView(data)
    with assert_raises():
        assign_swizzle[0, 1](dest, UserVector(True))
    assert_equal(dest.read(0), 101)
    assert_equal(dest.read(1), 102)
    assign_swizzle[2, 0](dest, user)
    assert_equal(dest.read(0), 5)
    assert_equal(dest.read(1), 1)


def test_owning_elements() raises:
    var data: Array[String, 3] = ["a", "b", "c"]
    var view = FixedVectorView(data)
    assign_swizzle[2, 1, 0](view)
    assert_equal(view.read(0), "c")
    assert_equal(view.read(1), "b")
    assert_equal(view.read(2), "a")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
