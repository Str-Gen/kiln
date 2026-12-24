"""Validated gather cycles and independent index maps."""
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    Permutation,
    PermutationError,
    apply_permutation,
    invert_permutation,
    next_permutation,
)


def _cycles(indices: ImmSpan[Int, _]) -> Int:
    var visited = List[Bool](length=len(indices), fill=False)
    var cycles = 0
    for i in range(len(indices)):
        if not visited[i]:
            cycles += 1
            var j = i
            while not visited[j]:
                visited[j] = True
                j = indices[j]
    return cycles


def test_permutation_exhaustive_cycles() raises:
    var indices = List[Int]()
    var count = 0
    for n in range(9):
        var original = List[Int]()
        for i in range(n):
            original.append(41 - 2 * i)
        while True:
            var plan = Permutation(indices)
            var inv = invert_permutation(indices)
            assert_equal(len(plan), n)
            assert_equal(plan.swap_count(), n - _cycles(indices))
            var expected = List[Int]()
            for i in range(n):
                expected.append(original[indices[i]])
                assert_equal(inv[indices[i]], i)
            var data = original.copy()
            apply_permutation(data, indices)
            assert_equal(data, expected)
            plan.apply_inverse(data)
            assert_equal(data, original)
            plan.apply(data)
            assert_equal(data, expected)
            apply_permutation(data, inv)
            assert_equal(data, original)
            count += 1
            if not next_permutation(indices):
                break
        indices.append(n)
    assert_equal(count, 46234)


def test_permutation_validation_is_transactional() raises:
    var a: List[Int] = [41, 52, 63, 74]
    var expected = a.copy()
    var cases: List[List[Int]] = [
        [1, 2, 0],
        [3, 2, 1, -1],
        [3, 2, 1, Int.min],
        [3, 2, 1, Int.max],
        [1, 2, 3, 4],
        [1, 2, 3, 3],
        [0, 0, -1, 1],
    ]
    for indices in cases:
        var err = PermutationError.invalid_index
        if len(indices) != len(a):
            err = PermutationError.length_mismatch
        elif indices[2] == indices[3] or indices[0] == indices[1]:
            err = PermutationError.duplicate_index
        var rejected = False
        try:
            apply_permutation(a, indices)

        except e:
            assert_equal(e, err)
            rejected = True
        assert_true(rejected)
        assert_equal(a, expected)
        if len(indices) == len(a):
            with assert_raises():
                _ = Permutation(indices)
            with assert_raises():
                _ = invert_permutation(indices)
    var map: List[Int] = [2, 0, 1]
    var plan = Permutation(map)
    with assert_raises():
        plan.apply(a)
    with assert_raises():
        plan.apply_inverse(a)
    with assert_raises():
        _ = plan.gathered[4](a)
    assert_equal(a, expected)


@fieldwise_init
struct Parcel(Movable):
    var tag: Int
    var payload: String
    var drops: ArcPointer[List[Int]]

    def __deinit__(deinit self):
        self.drops[][self.tag] += 1


def test_permutation_plan_owns_indices_and_moves_once() raises:
    var indices: List[Int] = [0, 3, 2, 4, 1]
    var plan = Permutation(indices)
    var cloned = plan.copy()
    indices.clear()
    var drops = ArcPointer[List[Int]](List[Int](length=7, fill=0))
    var items = List[Parcel]()
    for i in range(7):
        items.append(Parcel(i, String(i), drops.copy()))
    plan.apply(Span(items)[1:6])
    var want: List[Int] = [0, 1, 4, 3, 5, 2, 6]
    for i in range(7):
        assert_equal(items[i].tag, want[i])
        assert_equal(items[i].payload, String(want[i]))
    cloned.apply_inverse(Span(items)[1:6])
    for i in range(7):
        assert_equal(items[i].tag, i)
        assert_equal(drops[][i], 0)
    items.clear()
    assert_equal(drops[], List[Int](length=7, fill=1))


def test_permutation_gather_unaligned_and_tail() raises:
    var values = List[Int32]()
    for i in range(280):
        values.append(Int32(i * 79 - 11))
    for n in range(259):
        var indices = List[Int]()
        for i in range(n):
            indices.append((i + n // 2 + 1) % n)
        var plan = Permutation(indices)
        var input = Span(values)[3 : 3 + n]
        var want = List[Int32]()
        for i in indices:
            want.append(input[i])
        comptime for w in [1, 2, 4, 8, 16, 32, 64]:
            assert_equal(plan.gathered[w](input), want)


def test_permutation_gather_float_and_byte() raises:
    var bytes: List[UInt8] = [9, 0, 22, 3, 255, 17, 26, 2, 41]
    var values: List[Float64] = [1.5, 0.0, -1.0, 2.0, 4.0, 0.5, 3.0, -9.0, 8.0]
    var map: List[Int] = [4, 1, 0, 2, 5, 8, 7, 6, 3]
    var plan = Permutation(map)
    var b = plan.gathered[8](bytes)
    assert_equal(plan.gathered(bytes), b)
    var x = plan.gathered[4](values)
    plan.apply_inverse(b)
    plan.apply_inverse(x)
    assert_equal(b, bytes)
    assert_equal(x, values)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
