"""Textbook operations, live handles and comparison counts of value heaps."""

from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_equal,
    assert_false,
    assert_raises,
    assert_true,
)
from datastructures.binomial_heap import BinomialHeap
from datastructures.d_ary_heap import DAryHeap
from datastructures.fibonacci_heap import FibonacciHeap
from datastructures.heaps import HeapHandle
from datastructures.pairing_heap import PairingHeap
from datastructures.priority_heap import PriorityHeap
from datastructures.skew_heap import SkewHeap


@fieldwise_init
struct Counted(Comparable, Copyable, Movable):
    """An integer that counts every order test it takes part in."""

    var value: Int
    var tests: ArcPointer[Int]

    def __lt__(self, other: Self) -> Bool:
        var tests = self.tests
        tests[] += 1
        return self.value < other.value

    def __eq__(self, other: Self) -> Bool:
        return self.value == other.value


struct Random(Movable):
    var state: UInt64

    def __init__(out self, seed: UInt64):
        self.state = seed

    def below(mut self, n: Int) -> Int:
        self.state = self.state * 6364136223846793005 + 1442695040888963407
        return Int((self.state >> 33) % UInt64(n))


def least(model: Dict[Int, Int]) -> Int:
    var best = Int.max
    for entry in model.items():
        best = min(best, entry.value)
    return best


def test_binomial_handle_model() raises:
    var heap = BinomialHeap[Int]()
    var model = Dict[Int, Int]()
    var handles = List[HeapHandle[Int]]()
    var random = Random(41)
    for step in range(6000):
        var op = random.below(12)
        if op < 4 or not model:
            var id = len(handles)
            # Distinct residues identify each value after any decrease.
            var value = random.below(500) * 8192 + id
            handles.append(heap.insert(value))
            model[id] = value
        elif op < 8:
            var id = random.below(len(handles))
            if id in model:
                var value = model[id] - random.below(80) * 8192
                heap.decrease_key(handles[id], value)
                model[id] = value
        elif op == 8:
            var id = random.below(len(handles))
            if id in model:
                assert_equal(heap.delete(handles[id]), model.pop(id))
        elif op == 9:
            var best = least(model)
            assert_equal(heap.extract_min(), best)
            _ = model.pop(best % 8192)
        else:
            var donor = BinomialHeap[Int]()
            for _ in range(random.below(9)):
                var id = len(handles)
                var value = random.below(500) * 8192 + id
                handles.append(donor.insert(value))
                model[id] = value
            heap.union(donor)
            assert_equal(len(donor), 0)
            donor.validate()
        assert_equal(len(heap), len(model))
        if step % 7 == 0:
            heap.validate()
            for id in range(len(handles)):
                assert_equal(id in model, heap.contains(handles[id]))
                assert_equal(id in model, not handles[id].expired())
                if id in model:
                    assert_equal(heap[handles[id]], model[id])
        if model:
            assert_equal(heap.minimum(), least(model))
    assert_true(len(handles) < 8192)


def test_fibonacci_handle_model() raises:
    var heap = FibonacciHeap[Int]()
    var model = Dict[Int, Int]()
    var handles = List[HeapHandle[Int]]()
    var random = Random(97)
    for step in range(6000):
        var op = random.below(12)
        if op < 4 or not model:
            var id = len(handles)
            var value = random.below(500) * 8192 + id
            handles.append(heap.insert(value))
            model[id] = value
        elif op < 8:
            var id = random.below(len(handles))
            if id in model:
                var value = model[id] - random.below(80) * 8192
                heap.decrease_key(handles[id], value)
                model[id] = value
        elif op == 8:
            var id = random.below(len(handles))
            if id in model:
                assert_equal(heap.delete(handles[id]), model.pop(id))
        elif op == 9:
            var best = least(model)
            assert_equal(heap.extract_min(), best)
            _ = model.pop(best % 8192)
        else:
            var donor = FibonacciHeap[Int]()
            for _ in range(random.below(9)):
                var id = len(handles)
                var value = random.below(500) * 8192 + id
                handles.append(donor.insert(value))
                model[id] = value
            heap.union(donor)
            assert_equal(len(donor), 0)
            donor.validate()
        assert_equal(len(heap), len(model))
        if step % 7 == 0:
            heap.validate()
            for id in range(len(handles)):
                assert_equal(id in model, heap.contains(handles[id]))
                assert_equal(id in model, not handles[id].expired())
                if id in model:
                    assert_equal(heap[handles[id]], model[id])
        if model:
            assert_equal(heap.minimum(), least(model))
    assert_true(len(handles) < 8192)


def test_binomial_handle_errors() raises:
    var heap = BinomialHeap[String]()
    var other = BinomialHeap[String]()
    var a = heap.insert("m")
    var b = other.insert("m")
    var copied = heap.copy()
    assert_false(copied.contains(a))
    with assert_raises():
        heap.decrease_key(b, "a")
    with assert_raises():
        _ = heap.delete(b)
    with assert_raises():
        heap.decrease_key(a, "z")
    assert_equal(heap[a], "m")
    heap.decrease_key(a, "m")
    assert_equal(heap.delete(a), "m")
    assert_true(a.expired())
    with assert_raises():
        _ = heap[a]
    with assert_raises():
        _ = heap.extract_min()
    # A handle also survives a move of its heap and expires with it.
    var moved = other^
    assert_equal(moved[b], "m")
    _ = moved^
    assert_true(b.expired())
    assert_equal(copied.extract_min(), "m")


def test_fibonacci_handle_errors() raises:
    var heap = FibonacciHeap[String]()
    var other = FibonacciHeap[String]()
    var a = heap.insert("m")
    var b = other.insert("m")
    var copied = heap.copy()
    assert_false(copied.contains(a))
    with assert_raises():
        heap.decrease_key(b, "a")
    with assert_raises():
        _ = heap.delete(b)
    with assert_raises():
        heap.decrease_key(a, "z")
    assert_equal(heap[a], "m")
    heap.decrease_key(a, "m")
    assert_equal(heap.delete(a), "m")
    assert_true(a.expired())
    with assert_raises():
        _ = heap[a]
    with assert_raises():
        _ = heap.extract_min()
    var moved = other^
    assert_equal(moved[b], "m")
    _ = moved^
    assert_true(b.expired())
    assert_equal(copied.extract_min(), "m")


def test_handles_after_union_chain() raises:
    # Repeated unions in both directions join many ownership identities.
    var heap = FibonacciHeap[Int]()
    var handles = List[HeapHandle[Int]]()
    for i in range(300):
        var fresh = FibonacciHeap[Int]()
        handles.append(fresh.insert(1000 + i))
        if i % 2:
            heap.union(fresh)
        else:
            fresh.union(heap)
            swap(heap, fresh)
    var stranger = FibonacciHeap[Int]()
    _ = stranger.insert(0)
    for i in range(300):
        assert_true(heap.contains(handles[i]))
        assert_false(stranger.contains(handles[i]))
        heap.decrease_key(handles[i], i)
    heap.validate()
    for i in range(300):
        assert_equal(heap.extract_min(), i)
        assert_true(handles[i].expired())


def fill[
    H: PriorityHeap
](mut heap: H, make: Some[def(Int) -> H.Element], n: Int):
    for i in range(n):
        heap.push(make((i * 7919) % n))


def merge_tests[
    H: PriorityHeap
](
    make: Some[def(Int) -> H.Element], tests: ArcPointer[Int], n: Int, m: Int
) raises -> Int:
    var heap = H()
    var donor = H()
    fill(heap, make, n)
    fill(donor, make, m)
    var before = tests[]
    heap.union(donor)
    var used = tests[] - before
    heap.validate()
    assert_equal(len(heap), n + m)
    return used


def test_meld_comparisons() raises:
    var tests = ArcPointer(0)

    def make(i: Int) {imm} -> Counted:
        return Counted(i, tests)

    # Comparisons must not follow the donor size.
    for m in [1, 64, 4096, 8191]:
        assert_true(
            merge_tests[FibonacciHeap[Counted]](make, tests, 8191, m) <= 1
        )
        assert_true(
            merge_tests[PairingHeap[Counted]](make, tests, 8191, m) <= 1
        )
        # At most 14 ranks, one link and one minimum test each.
        assert_true(
            merge_tests[BinomialHeap[Counted]](make, tests, 8191, m) <= 28
        )
    # The smaller side decides the work of a d-ary merge.
    assert_true(merge_tests[DAryHeap[Counted]](make, tests, 8191, 1) <= 14)
    assert_true(merge_tests[DAryHeap[Counted]](make, tests, 1, 8191) <= 14)
    assert_true(
        merge_tests[DAryHeap[Counted]](make, tests, 8191, 8191) <= 4 * 8191
    )


def test_amortized_insertion_comparisons() raises:
    var tests = ArcPointer(0)
    var binomial = BinomialHeap[Counted]()
    for i in range(1 << 14):
        binomial.push(Counted(-i, tests))
    # Fewer than n links, and one minimum test per insertion.
    assert_true(tests[] < 2 << 14)
    tests[] = 0
    var fibonacci = FibonacciHeap[Counted]()
    var handles = List[HeapHandle[Counted]]()
    for i in range(1 << 14):
        handles.append(fibonacci.insert(Counted(i, tests)))
    assert_true(tests[] < 1 << 14)
    _ = fibonacci.extract_min()
    tests[] = 0
    for i in range((1 << 14) - 1, 0, -1):
        fibonacci.decrease_key(handles[i], Counted(-i, tests))
    # Each call compares the new value a constant number of times. Every
    # cascading cut consumes the mark left by an earlier call.
    assert_true(tests[] <= 6 << 14)
    fibonacci.validate()


def test_long_chains_are_released_iteratively() raises:
    comptime N = 1_000_000
    # Descending pushes nest a pairing heap N levels deep.
    var pairing = PairingHeap[Int]()
    var skew = SkewHeap[Int]()
    var fibonacci = FibonacciHeap[Int]()
    for i in range(N):
        pairing.push(-i)
        skew.push(-i)
        fibonacci.push(-i)
    var pairing_copy = pairing.copy()
    var skew_copy = skew.copy()
    var fibonacci_copy = fibonacci.copy()
    pairing.clear()
    skew.clear()
    fibonacci.clear()
    assert_equal(pairing_copy.pop(), 1 - N)
    assert_equal(skew_copy.pop(), 1 - N)
    assert_equal(fibonacci_copy.pop(), 1 - N)
    assert_equal(len(pairing), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
