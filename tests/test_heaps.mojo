"""Independent scan-model tests for all five public heap variants."""
from std.testing import assert_true, assert_raises, TestSuite
from std.sys import size_of
from datastructures import (
    PriorityHeap,
    DAryHeap,
    BinomialHeap,
    FibonacciHeap,
    PairingHeap,
    SkewHeap,
)


def same[T: Equatable](a: T, b: T) raises:
    assert_true(a == b)


def ascending[T: Comparable](a: T, b: T) -> Bool:
    return a < b


def descending[T: Comparable](a: T, b: T) -> Bool:
    return b < a


def model_best[
    T: Copyable & Deinitable & Comparable, less: def(T, T) thin -> Bool
](values: List[T]) -> Int:
    var best = 0
    for i in range(1, len(values)):
        if less(values[i], values[best]):
            best = i
    return best


def exercise[
    H: PriorityHeap, less: def(H.Element, H.Element) thin -> Bool
](values: List[H.Element]) raises:
    var heap = H()
    var model = List[H.Element]()
    heap.validate()
    with assert_raises():
        _ = heap.peek()
    with assert_raises():
        _ = heap.pop()
    var state = UInt64(20260930)
    for step in range(2400):
        state = state * 6364136223846793005 + 1442695040888963407
        var op = Int((state >> 16) % 9)
        var index = Int((state >> 32) % UInt64(len(values)))
        if op < 4:
            heap.push(values[index].copy())
            model.append(values[index].copy())
        elif op == 4 and len(model) > 0:
            var best = model_best[H.Element, less](model)
            same(heap.pop(), model[best])
            model.swap_elements(best, len(model) - 1)
            _ = model.pop()
        elif op == 5:
            var donor = H()
            var donor_model = List[H.Element]()
            # Leave holes in donor, checking each removal independently.
            for i in range(7):
                donor.push(values[(index + i) % len(values)].copy())
                donor_model.append(values[(index + i) % len(values)].copy())
            for _ in range(3):
                var best = model_best[H.Element, less](donor_model)
                same(donor.pop(), donor_model[best])
                donor_model.swap_elements(best, len(donor_model) - 1)
                _ = donor_model.pop()
            while len(donor_model) > 0:
                model.append(donor_model.pop())
            heap.merge(donor)
            same(len(donor), 0)
            donor.validate()
            donor.push(values[index].copy())
            same(donor.pop(), values[index])
            donor.validate()
        elif op == 6:
            var duplicate = heap.copy()
            var expected = model.copy()
            while len(expected) > 0:
                var best = model_best[H.Element, less](expected)
                same(duplicate.pop(), expected[best])
                expected.swap_elements(best, len(expected) - 1)
                _ = expected.pop()
            duplicate.validate()
        elif op == 7 and step % 31 == 0:
            heap.clear()
            model.clear()
        elif op == 8:
            var empty = H()
            heap.merge(empty)
        heap.validate()
        same(len(heap), len(model))
        if len(model) > 0:
            same(heap.peek(), model[model_best[H.Element, less](model)])
    while len(model) > 0:
        var best = model_best[H.Element, less](model)
        same(heap.pop(), model[best])
        model.swap_elements(best, len(model) - 1)
        _ = model.pop()
        heap.validate()
    with assert_raises():
        _ = heap.pop()
    heap.clear()
    heap.clear()
    heap.validate()
    # Empty receiver and logically empty donor with retained slots.
    var donor = H()
    donor.push(values[0].copy())
    heap.merge(donor)
    same(heap.pop(), values[0])
    donor.merge(heap)
    heap.validate()
    donor.validate()


def adversarial[H: PriorityHeap](values: List[H.Element]) raises:
    var heap = H()
    for _ in range(2):
        for i in range(len(values)):
            heap.push(values[i].copy())
        heap.validate()
        var copied = heap.copy()
        for i in range(len(values)):
            same(heap.pop(), values[i])
            same(copied.pop(), values[i])
        heap.validate()
        copied.validate()
    for i in range(len(values) - 1, -1, -1):
        heap.push(values[i].copy())
    heap.validate()
    for i in range(len(values)):
        same(heap.pop(), values[i])
    heap.validate()


def test_integer_variants() raises:
    comptime MAX_INT = ((1 << (size_of[Int]() * 8 - 2)) - 1) * 2 + 1
    var values: List[Int] = [-MAX_INT - 1, -31, -1, 0, 0, 0, 1, 7, MAX_INT]
    exercise[DAryHeap[Int, 2], ascending[Int]](values)
    exercise[DAryHeap[Int, 3], ascending[Int]](values)
    exercise[DAryHeap[Int, 8], ascending[Int]](values)
    exercise[BinomialHeap[Int], ascending[Int]](values)
    exercise[FibonacciHeap[Int], ascending[Int]](values)
    exercise[PairingHeap[Int], ascending[Int]](values)
    exercise[SkewHeap[Int], ascending[Int]](values)


def test_reverse_order() raises:
    var values: List[Int] = [-7, 0, 0, 2, 8]
    exercise[DAryHeap[Int, 4, descending[Int]], descending[Int]](values)
    exercise[BinomialHeap[Int, descending[Int]], descending[Int]](values)
    exercise[FibonacciHeap[Int, descending[Int]], descending[Int]](values)
    exercise[PairingHeap[Int, descending[Int]], descending[Int]](values)
    exercise[SkewHeap[Int, descending[Int]], descending[Int]](values)


def test_owned_strings() raises:
    var values: List[String] = [
        "",
        "alpha",
        "alpha",
        "zebra",
        "a long independently owned string",
    ]
    exercise[DAryHeap[String, 4], ascending[String]](values)
    exercise[BinomialHeap[String], ascending[String]](values)
    exercise[FibonacciHeap[String], ascending[String]](values)
    exercise[PairingHeap[String], ascending[String]](values)
    exercise[SkewHeap[String], ascending[String]](values)


def test_adversarial_shapes() raises:
    var values = List[Int]()
    for i in range(4096):
        values.append(i)
    adversarial[DAryHeap[Int, 16]](values)
    adversarial[BinomialHeap[Int]](values)
    adversarial[FibonacciHeap[Int]](values)
    adversarial[PairingHeap[Int]](values)
    adversarial[SkewHeap[Int]](values)


def test_heapify_and_large_arity() raises:
    for n in range(130):
        var values = List[Int]()
        for i in range(n - 1, -1, -1):
            values.append(i)
        var heap = DAryHeap[Int, 7](values)
        heap.validate()
        for i in range(n):
            same(heap.pop(), i)
        same(len(values), n)
    var heap = DAryHeap[Int, 1000000]([3, 0, 2, 1])
    heap.validate()
    for i in range(4):
        same(heap.pop(), i)
    var empty = DAryHeap[Int, 3](List[Int]())
    empty.validate()


@fieldwise_init
struct Payload(Comparable, Copyable, Movable):
    var priority: Int
    var serial: Int
    var text: List[String]

    def __lt__(self, other: Self) -> Bool:
        return self.priority < other.priority

    def __eq__(self, other: Self) -> Bool:
        return self.priority == other.priority and self.serial == other.serial


def test_payload_DAryHeap() raises:
    var heap = DAryHeap[Payload]()
    for i in range(257):
        heap.push(
            Payload(
                i % 7,
                i,
                [
                    "independently owned payload string longer than inline"
                    " storage"
                ],
            )
        )
    var copied = heap.copy()
    var copied_top = copied.pop()
    copied_top.text[0] = "changed copied payload"
    var top = heap.peek()
    top.text[0] = "changed snapshot"
    same(
        heap.peek().text[0],
        "independently owned payload string longer than inline storage",
    )
    copied.clear()
    var donor = DAryHeap[Payload]()
    donor.push(Payload(-1, 257, ["donor"]))
    heap.merge(donor)
    same(heap.pop().text[0], "donor")
    var seen = List[Bool](length=257, fill=False)
    var last = -1
    while len(heap) > 0:
        var value = heap.pop()
        assert_true(value.priority >= last)
        last = value.priority
        assert_true(not seen[value.serial])
        seen[value.serial] = True
        same(
            value.text[0],
            "independently owned payload string longer than inline storage",
        )
        value.text[0] = "changed result"
        heap.validate()
    for i in range(257):
        assert_true(seen[i])


def test_payload_BinomialHeap() raises:
    var heap = BinomialHeap[Payload]()
    for i in range(257):
        heap.push(
            Payload(
                i % 7,
                i,
                [
                    "independently owned payload string longer than inline"
                    " storage"
                ],
            )
        )
    var copied = heap.copy()
    var copied_top = copied.pop()
    copied_top.text[0] = "changed copied payload"
    var top = heap.peek()
    top.text[0] = "changed snapshot"
    same(
        heap.peek().text[0],
        "independently owned payload string longer than inline storage",
    )
    copied.clear()
    var donor = BinomialHeap[Payload]()
    donor.push(Payload(-1, 257, ["donor"]))
    heap.merge(donor)
    same(heap.pop().text[0], "donor")
    var seen = List[Bool](length=257, fill=False)
    var last = -1
    while len(heap) > 0:
        var value = heap.pop()
        assert_true(value.priority >= last)
        last = value.priority
        assert_true(not seen[value.serial])
        seen[value.serial] = True
        same(
            value.text[0],
            "independently owned payload string longer than inline storage",
        )
        value.text[0] = "changed result"
        heap.validate()
    for i in range(257):
        assert_true(seen[i])


def test_payload_FibonacciHeap() raises:
    var heap = FibonacciHeap[Payload]()
    for i in range(257):
        heap.push(
            Payload(
                i % 7,
                i,
                [
                    "independently owned payload string longer than inline"
                    " storage"
                ],
            )
        )
    var copied = heap.copy()
    var copied_top = copied.pop()
    copied_top.text[0] = "changed copied payload"
    var top = heap.peek()
    top.text[0] = "changed snapshot"
    same(
        heap.peek().text[0],
        "independently owned payload string longer than inline storage",
    )
    copied.clear()
    var donor = FibonacciHeap[Payload]()
    donor.push(Payload(-1, 257, ["donor"]))
    heap.merge(donor)
    same(heap.pop().text[0], "donor")
    var seen = List[Bool](length=257, fill=False)
    var last = -1
    while len(heap) > 0:
        var value = heap.pop()
        assert_true(value.priority >= last)
        last = value.priority
        assert_true(not seen[value.serial])
        seen[value.serial] = True
        same(
            value.text[0],
            "independently owned payload string longer than inline storage",
        )
        value.text[0] = "changed result"
        heap.validate()
    for i in range(257):
        assert_true(seen[i])


def test_payload_PairingHeap() raises:
    var heap = PairingHeap[Payload]()
    for i in range(257):
        heap.push(
            Payload(
                i % 7,
                i,
                [
                    "independently owned payload string longer than inline"
                    " storage"
                ],
            )
        )
    var copied = heap.copy()
    var copied_top = copied.pop()
    copied_top.text[0] = "changed copied payload"
    var top = heap.peek()
    top.text[0] = "changed snapshot"
    same(
        heap.peek().text[0],
        "independently owned payload string longer than inline storage",
    )
    copied.clear()
    var donor = PairingHeap[Payload]()
    donor.push(Payload(-1, 257, ["donor"]))
    heap.merge(donor)
    same(heap.pop().text[0], "donor")
    var seen = List[Bool](length=257, fill=False)
    var last = -1
    while len(heap) > 0:
        var value = heap.pop()
        assert_true(value.priority >= last)
        last = value.priority
        assert_true(not seen[value.serial])
        seen[value.serial] = True
        same(
            value.text[0],
            "independently owned payload string longer than inline storage",
        )
        value.text[0] = "changed result"
        heap.validate()
    for i in range(257):
        assert_true(seen[i])


def test_payload_SkewHeap() raises:
    var heap = SkewHeap[Payload]()
    for i in range(257):
        heap.push(
            Payload(
                i % 7,
                i,
                [
                    "independently owned payload string longer than inline"
                    " storage"
                ],
            )
        )
    var copied = heap.copy()
    var copied_top = copied.pop()
    copied_top.text[0] = "changed copied payload"
    var top = heap.peek()
    top.text[0] = "changed snapshot"
    same(
        heap.peek().text[0],
        "independently owned payload string longer than inline storage",
    )
    copied.clear()
    var donor = SkewHeap[Payload]()
    donor.push(Payload(-1, 257, ["donor"]))
    heap.merge(donor)
    same(heap.pop().text[0], "donor")
    var seen = List[Bool](length=257, fill=False)
    var last = -1
    while len(heap) > 0:
        var value = heap.pop()
        assert_true(value.priority >= last)
        last = value.priority
        assert_true(not seen[value.serial])
        seen[value.serial] = True
        same(
            value.text[0],
            "independently owned payload string longer than inline storage",
        )
        value.text[0] = "changed result"
        heap.validate()
    for i in range(257):
        assert_true(seen[i])


def test_borrowed_heap_inputs_and_top() raises:
    var words: List[String] = ["skip", "z", "b", "c", "skip"]
    var dary = DAryHeap[String, 3](words[1:4])
    words[2] = "changed"
    ref first = dary.peek_ref()
    same(first, String("b"))
    same(dary.pop(), String("b"))
    same(dary.peek_ref(), String("c"))
    var empty = DAryHeap[String](words[1:1])
    with assert_raises():
        _ = empty.peek_ref()

    var node_heap = PairingHeap[String]()
    with assert_raises():
        _ = node_heap.peek_ref()
    node_heap.push(String("e"))
    node_heap.push(String("d"))
    ref top = node_heap.peek_ref()
    same(top, String("d"))
    same(node_heap.pop(), String("d"))
    same(node_heap.peek_ref(), String("e"))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
