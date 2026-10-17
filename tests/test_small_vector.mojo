from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import SmallVector


def test_basic() raises:
    var values = SmallVector[String, 2]()
    values.append("a")
    values.append("b")
    assert_true(values.is_inline())
    values.append("c")
    assert_false(values.is_inline())
    values[0] = "d"
    var copied = values.copy()
    var moved = values^
    assert_equal(moved.pop(), "c")
    assert_equal(copied[0], "d")
    moved.clear()
    assert_equal(len(moved), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()


def model_trace[N: Int]() raises:
    var values = SmallVector[Int, N]()
    var model = List[Int]()
    var state = UInt64(20261005)
    for step in range(3000):
        state = state * 6364136223846793005 + 1442695040888963407
        var operation = Int(state >> 32) % 11
        if operation < 6 or len(model) == 0:
            var value = Int(state % 1001) - 500
            values.append(value)
            model.append(value)
        elif operation == 6:
            assert_equal(values.pop(), model.pop())
        elif operation == 7:
            var index = Int(state % UInt64(len(model)))
            values[index] = step
            model[index] = step
        elif operation == 8:
            var capacity = values.capacity()
            values.reserve(len(model) + 7)
            assert_true(values.capacity() >= capacity)
        elif operation == 9:
            var copied = values.copy()
            values.clear()
            values = copied^
        else:
            values.clear()
            model.clear()
        assert_equal(len(values), len(model))
        for i in range(len(model)):
            assert_equal(values[i], model[i])


def test_deterministic_models() raises:
    model_trace[0]()
    model_trace[1]()
    model_trace[4]()
    model_trace[13]()


def test_boundaries_and_growth() raises:
    var values = SmallVector[Int, 3]()
    assert_equal(values.capacity(), 3)
    for i in range(3):
        values.append(i)
        assert_true(values.is_inline())
    values.reserve(3)
    assert_true(values.is_inline())
    values.append(3)
    assert_false(values.is_inline())
    assert_equal(values.capacity(), 6)
    for i in range(4, 100):
        values.append(i)
    assert_equal(values.capacity(), 192)
    for i in range(100):
        assert_equal(values[i], i)
    for i in range(99, -1, -1):
        assert_equal(values.pop(), i)
    assert_equal(values.capacity(), 192)
    assert_false(values.is_inline())
    values.clear()
    with assert_raises():
        _ = values.pop()
    with assert_raises():
        _ = values[0]
    with assert_raises():
        _ = values[-1]
    with assert_raises():
        values.reserve(-1)
    with assert_raises():
        values.reserve((1 << 62) - 1)
    assert_equal(values.capacity(), 192)
    values.append(42)
    assert_equal(values[0], 42)
    with assert_raises():
        values[1] = 77
    assert_equal(values[0], 42)
    var empty = SmallVector[String, 0]()
    assert_true(empty.is_inline())
    assert_equal(empty.capacity(), 0)
    empty.reserve(0)
    empty.append("zero")
    assert_false(empty.is_inline())
    assert_equal(empty.pop(), "zero")


def test_inline_copy_move_and_nested_ownership() raises:
    var values = SmallVector[List[String], 2]()
    values.append(["first"])
    var copied = values.copy()
    copied[0].append("second")
    assert_equal(len(values[0]), 1)
    var moved = values^
    assert_true(moved.is_inline())
    assert_equal(moved[0][0], "first")
    moved.append(["third"])
    moved.append(["fourth"])
    var heap_copy = moved.copy()
    moved[0][0] = "changed"
    assert_equal(heap_copy[0][0], "first")
    copied = moved^
    assert_false(copied.is_inline())
    assert_equal(copied[0][0], "changed")
    var outer = SmallVector[SmallVector[List[String], 2], 1]()
    outer.append(copied^)
    outer.append(heap_copy^)
    assert_equal(outer[1][2][0], "fourth")


# The counters outlive every Tracked instance. Only tests erase their origin,
# allowing independent verification while values are owned by the container.
struct Tracked(Copyable, Movable):
    var counts: Pointer[Int, MutUntrackedOrigin]
    var value: Int

    def __init__(
        out self, counts: Pointer[Int, MutUntrackedOrigin], value: Int
    ):
        self.counts = counts
        self.value = value
        self.counts[unsafe_offset=0] += 1

    def __init__(out self, *, copy: Self):
        self.counts = copy.counts
        self.value = copy.value
        self.counts[unsafe_offset=0] += 1
        self.counts[unsafe_offset=2] += 1

    def __init__(out self, *, deinit move: Self):
        self.counts = move.counts
        self.value = move.value
        self.counts[unsafe_offset=3] += 1

    def __deinit__(deinit self):
        self.counts[unsafe_offset=1] += 1


struct MoveOnly(Movable):
    var payload: Tracked

    def __init__(out self, var payload: Tracked):
        self.payload = payload^


def ownership_scope(counts: Pointer[Int, MutUntrackedOrigin]) raises:
    var values = SmallVector[Tracked, 2]()
    values.append(Tracked(counts, 10))
    values.append(Tracked(counts, 20))
    var moves = counts[unsafe_offset=3]
    var moved = values^
    assert_equal(counts[unsafe_offset=3] - moves, 2)
    var copied = moved.copy()
    assert_equal(counts[unsafe_offset=2], 2)
    copied.clear()
    assert_equal(counts[unsafe_offset=1], 2)
    moved.reserve(9)
    assert_equal(counts[unsafe_offset=1], 2)
    moves = counts[unsafe_offset=3]
    var heap_moved = moved^
    assert_equal(counts[unsafe_offset=3], moves)
    var popped = heap_moved.pop()
    assert_equal(popped.value, 20)
    assert_equal(counts[unsafe_offset=1], 2)
    _ = popped^
    assert_equal(counts[unsafe_offset=1], 3)
    heap_moved.append(Tracked(counts, 30))
    var replacement = SmallVector[Tracked, 2]()
    replacement.append(Tracked(counts, 40))
    replacement = heap_moved^
    assert_equal(counts[unsafe_offset=1], 4)
    assert_equal(len(replacement), 2)
    var only = SmallVector[MoveOnly, 1]()
    only.append(MoveOnly(Tracked(counts, 50)))
    only.append(MoveOnly(Tracked(counts, 60)))
    var only_moved = only^
    assert_equal(only_moved.pop().payload.value, 60)
    only_moved.clear()


def test_moves_and_exact_destruction() raises:
    var counts = List[Int](length=4, fill=0)
    ownership_scope(
        counts.unsafe_ptr().unsafe_origin_cast[MutUntrackedOrigin]()
    )
    assert_equal(counts[0], counts[1])
    assert_equal(counts[0], 8)


@fieldwise_init
struct Empty(Copyable, Movable):
    pass


def test_zero_sized_and_aligned_elements() raises:
    var empty = SmallVector[Empty, 0]()
    for _ in range(20):
        empty.append(Empty())
    var copied = empty.copy()
    assert_equal(len(copied), 20)
    empty.clear()
    var wide = SmallVector[SIMD[DType.float64, 8], 3]()
    for i in range(10):
        wide.append(SIMD[DType.float64, 8](i))
    for i in range(10):
        assert_equal(wide[i][7], Float64(i))


def test_reference_stability_without_growth() raises:
    var values = SmallVector[Int, 3]()
    values.append(12)
    var inline_address = Int(Pointer(to=values[0]))
    values.append(13)
    values.reserve(3)
    assert_equal(Int(Pointer(to=values[0])), inline_address)
    values.reserve(10)
    var heap_address = Int(Pointer(to=values[0]))
    assert_true(heap_address != inline_address)
    values.append(14)
    _ = values.pop()
    values.reserve(9)
    assert_equal(Int(Pointer(to=values[0])), heap_address)
    var moved = values^
    assert_equal(Int(Pointer(to=moved[0])), heap_address)


def inline_lifecycle(counts: Pointer[Int, MutUntrackedOrigin]) raises:
    var values = SmallVector[MoveOnly, 4]()
    values.append(MoveOnly(Tracked(counts, 1)))
    values.clear()
    values.clear()
    assert_equal(counts[unsafe_offset=1], 1)
    values.append(MoveOnly(Tracked(counts, 2)))
    _ = values.pop()
    assert_equal(counts[unsafe_offset=1], 2)
    values.append(MoveOnly(Tracked(counts, 3)))
    assert_true(values.is_inline())


def failing_scope(counts: Pointer[Int, MutUntrackedOrigin]) raises:
    var values = SmallVector[Tracked, 4]()
    values.append(Tracked(counts, 4))
    _ = values[1]


def test_inline_cleanup_and_error_unwinding() raises:
    var counts = List[Int](length=4, fill=0)
    var counters = counts.unsafe_ptr().unsafe_origin_cast[MutUntrackedOrigin]()
    inline_lifecycle(counters)
    assert_equal(counts[0], 3)
    assert_equal(counts[1], 3)
    with assert_raises():
        failing_scope(counters)
    assert_equal(counts[0], 4)
    assert_equal(counts[1], 4)
    var empty = SmallVector[String, 4]()
    var copied = empty.copy()
    var moved = copied^
    moved.reserve(12)
    assert_false(moved.is_inline())
    assert_equal(len(moved), 0)
    var heap_copy = moved.copy()
    assert_false(heap_copy.is_inline())
    assert_equal(heap_copy.capacity(), 12)
