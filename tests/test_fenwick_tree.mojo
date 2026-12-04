from std.testing import assert_equal, assert_raises, TestSuite
from datastructures import FenwickTree


def check_model[
    dtype: DType
](tree: FenwickTree[dtype], model: List[SIMD[dtype, 1]]) raises:
    assert_equal(len(tree), len(model))
    var prefix = SIMD[dtype, 1](0)
    assert_equal(tree.prefix_sum(0), prefix)
    var snapshot = tree.to_list()
    for i in range(len(model)):
        prefix += model[i]
        assert_equal(tree.prefix_sum(i + 1), prefix)
        assert_equal(tree.get(i), model[i])
        assert_equal(snapshot[i], model[i])
        # Independently check the stored dyadic-block invariant.
        var block = SIMD[dtype, 1](0)
        for j in range(i & (i + 1), i + 1):
            block += model[j]
        assert_equal(tree._tree[i], block)
    for start in range(len(model) + 1):
        var total = SIMD[dtype, 1](0)
        assert_equal(tree.range_sum(start, start), total)
        for end in range(start + 1, len(model) + 1):
            total += model[end - 1]
            assert_equal(tree.range_sum(start, end), total)


def test_exhaustive_small_builds() raises:
    # Every length <= 6 sequence over {-1,0,1}; checks every range.
    var combinations = 1
    for n in range(7):
        for code in range(combinations):
            var digits = code
            var model = List[Int64]()
            for _ in range(n):
                model.append(Int64(digits % 3 - 1))
                digits //= 3
            var tree = FenwickTree(model)
            check_model(tree, model)
        combinations *= 3


def exercise_type[dtype: DType]() raises:
    # Power-of-two boundaries, signed deltas, repeated sets, deterministic LCG.
    for n in [1, 2, 3, 7, 8, 9, 31, 32, 33, 65]:
        var model = List[SIMD[dtype, 1]]()
        for i in range(n):
            model.append(SIMD[dtype, 1](i % 7 - 3))
        var tree = FenwickTree[dtype](model)
        var state = UInt64(20260930)
        for step in range(240):
            state = state * 6364136223846793005 + 1442695040888963407
            var index = Int((state >> 32) % UInt64(n))
            var value = SIMD[dtype, 1](Int((state >> 16) % 17) - 8)
            if step % 3 == 0:
                tree.set(index, value)
                model[index] = value
            else:
                tree.add(index, value)
                model[index] += value
            if step % 23 == 0:
                check_model(tree, model)
        check_model(tree, model)
        var copied = tree.copy()
        tree.reset(-2)
        check_model(copied, model)
        for i in range(n):
            model[i] = -2
        check_model(tree, model)
        var snapshot = tree.to_list()
        snapshot[0] = 7
        assert_equal(tree.get(0), SIMD[dtype, 1](-2))
        tree.reset()
        for i in range(n):
            model[i] = 0
        check_model(tree, model)
        var moved = tree^
        moved.add(n - 1, 3)
        model[n - 1] = 3
        check_model(moved, model)


def test_signed_specializations() raises:
    exercise_type[DType.int8]()
    exercise_type[DType.int16]()
    exercise_type[DType.int32]()
    exercise_type[DType.int64]()


def test_empty_and_invalid() raises:
    var empty = FenwickTree()
    var model = List[Int64]()
    check_model(empty, model)
    empty.reset(5)
    var copied = empty.copy()
    check_model(copied, model)
    with assert_raises():
        _ = FenwickTree(-1)
    for n in [0, 1, 5]:
        var tree = FenwickTree(n)
        for index in [-1, n, n + 1]:
            with assert_raises():
                tree.add(index, 1)
            with assert_raises():
                tree.set(index, 2)
            with assert_raises():
                _ = tree.get(index)
        for end in [-1, n + 1]:
            with assert_raises():
                _ = tree.prefix_sum(end)
        with assert_raises():
            _ = tree.range_sum(-1, n)
        with assert_raises():
            _ = tree.range_sum(0, n + 1)
        with assert_raises():
            _ = tree.range_sum(1, 0)
        with assert_raises():
            _ = tree.range_sum(0, -1)
        assert_equal(tree.prefix_sum(n), Int64(0))


def test_limits_and_input_ownership() raises:
    var input: List[Int64] = [
        9223372036854775807,
        1,
        -1,
        -9223372036854775807 - 1,
    ]
    input.reserve(4096)
    var tree = FenwickTree(input)
    assert_equal(tree._tree.capacity(), len(input))
    check_model(tree, input)
    assert_equal(tree.prefix_sum(2), Int64(-9223372036854775807 - 1))
    tree.set(0, -9223372036854775807 - 1)
    input[0] = -9223372036854775807 - 1
    check_model(tree, input)
    tree.add(0, -1)
    input[0] = 9223372036854775807
    check_model(tree, input)
    input[0] = 0
    assert_equal(tree.get(0), Int64(9223372036854775807))
    tree.reset(9223372036854775807)
    for i in range(len(input)):
        input[i] = 9223372036854775807
    check_model(tree, input)


def test_borrowed_slice() raises:
    var values: List[Int16] = [99, 2, 4, -1, 99]
    var tree = FenwickTree[DType.int16](values[1:4])
    values[2] = 100
    assert_equal(len(tree), 3)
    assert_equal(tree.prefix_sum(3), 5)
    assert_equal(tree.get(1), 4)
    var empty = FenwickTree[DType.int16](values[1:1])
    assert_equal(empty.prefix_sum(0), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
