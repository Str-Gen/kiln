from std.collections import BinaryHeap
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import MinMaxHeap


def _audit(h: MinMaxHeap[Int], sorted: List[Int]) raises:
    assert_equal(len(h), len(sorted))
    if sorted:
        assert_equal(h.peek_min(), sorted[0])
        assert_equal(h.peek_max(), sorted[len(sorted) - 1])
    for j in range(len(h)):
        var i = j
        var odd = False
        while i:
            odd = not odd
            i = (i - 1) // 2
        i = j
        while i:
            i = (i - 1) // 2
            odd = not odd
            if odd:
                assert_true(h._data[j] <= h._data[i])
            else:
                assert_true(h._data[j] >= h._data[i])


def _drain(mut h: MinMaxHeap[Int], mut model: List[Int], var high: Bool) raises:
    _audit(h, model)
    while model:
        if high:
            assert_equal(h.pop_max(), model.pop())
        else:
            assert_equal(h.pop_min(), model.pop(0))
        high = not high
        _audit(h, model)


def test_all_short_duplicate_sequences() raises:
    var count = 1
    for n in range(9):
        for code in range(count):
            var h = MinMaxHeap[Int]()
            var model = List[Int]()
            var x = code
            for _ in range(n):
                h.push(x % 3)
                model.append(x % 3)
                x //= 3
            sort(model)
            _drain(h, model, code % 2 == 0)
        count *= 3


def test_seeded_mutation_and_level_invariants() raises:
    var seed = UInt64(9301)
    var h = MinMaxHeap[Int]()
    var model = List[Int]()
    for i in range(3072):
        seed = seed * 6364136223846793005 + 1442695040888963407
        if not model or seed >> 61 < 5:
            var x = Int(seed >> 32) % 127 - 63
            h.push(x)
            model.append(x)
            sort(model)
        elif i % 2:
            assert_equal(h.pop_max(), model.pop())
        else:
            assert_equal(h.pop_min(), model.pop(0))
        _audit(h, model)
    _drain(h, model, False)


def test_sorted_inputs_against_pinned_heap() raises:
    for reverse in [False, True]:
        var h = MinMaxHeap[Int]()
        var direct = BinaryHeap[Int]()
        for i in range(8193):
            var x = -i if reverse else i
            h.push(x)
            direct.push(x)
        while len(direct):
            assert_equal(h.peek_max(), direct.peek())
            assert_equal(h.pop_max(), direct.pop())


def _greater(a: String, b: String) -> Bool:
    return a > b


def test_order_and_empty() raises:
    var h = MinMaxHeap[String, _greater]()
    with assert_raises():
        _ = h.pop_min()
    with assert_raises():
        _ = h.pop_max()
    with assert_raises():
        _ = h.peek_min()
    with assert_raises():
        _ = h.peek_max()
    for x in ["ab", "a", "z", "m", "k", "a"]:
        h.push(x.copy())
    assert_equal(h.pop_min(), String("z"))
    assert_equal(h.pop_max(), String("a"))
    assert_equal(h.peek_max(), String("a"))
    var a = MinMaxHeap[Int]()
    for x in [Int.max, Int.min, Int.max, Int.min, 0, 1, -1]:
        a.push(x)
    for x in [Int.max, Int.max, 1, 0, -1, Int.min, Int.min]:
        assert_equal(a.pop_max(), x)


def test_bottom_up_construction() raises:
    var seed = UInt64(4417)
    for n in range(200):
        var values = List[Int]()
        for i in range(n):
            seed = seed * 6364136223846793005 + 1442695040888963407
            values.append(
                Int(seed >> 40) % 50 if n % 3 else i * (n % 2 * 2 - 1)
            )
        var model = values.copy()
        sort(model)
        var h = MinMaxHeap(values^)
        _audit(h, model)
        if n:
            assert_equal(h.minimum(), model[0])
            assert_equal(h.maximum(), model[n - 1])
            assert_equal(h.extract_max(), model.pop())
        if n > 1:
            assert_equal(h.extract_min(), model.pop(0))
        h.insert(25)
        model.append(25)
        sort(model)
        _drain(h, model, False)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
