from std.testing import (
    assert_equal,
    assert_true,
    assert_false,
    assert_raises,
    TestSuite,
)
from datastructures import IntervalMap, IntervalValuePolicy, IntIntervalSum


def check_model(mapping: IntervalMap[Int], model: List[Int]) raises:
    assert_true(mapping.validate())
    var segments = mapping.segments()
    var domain = mapping.domain()
    assert_true(domain.validate())
    var count = 0
    var i = 0
    while i < len(model):
        assert_equal(mapping.get(i - 16), model[i])
        assert_equal(mapping.contains(i - 16), model[i] != 0)
        assert_equal(domain.contains(i - 16), model[i] != 0)
        if model[i] == 0:
            i += 1
            continue
        var start = i
        var value = model[i]
        while i < len(model) and model[i] == value:
            assert_equal(mapping.get(i - 16), value)
            assert_true(mapping.contains(i - 16))
            assert_true(domain.contains(i - 16))
            i += 1
        assert_true(count < len(segments))
        assert_equal(segments[count].low, start - 16)
        assert_equal(segments[count].high, i - 16)
        assert_equal(segments[count].value, value)
        count += 1
    assert_equal(len(mapping), count)
    assert_equal(len(segments), count)
    assert_equal(mapping.get(-17), 0)
    assert_equal(mapping.get(16), 0)


def test_mixed_add_assign_erase() raises:
    var mapping = IntervalMap[Int]()
    var model = List[Int](length=32, fill=0)
    var state = UInt64(20261001)
    for step in range(2000):
        state = state * 6364136223846793005 + 1442695040888963407
        var low = Int((state >> 32) % 33)
        var high = Int((state >> 16) % 33)
        if high < low:
            swap(low, high)
        var value = Int((state >> 24) % 9) - 4
        var op = state % 3
        if step % 101 == 0:
            mapping.clear()
            for i in range(32):
                model[i] = 0
        elif op == 0:
            mapping.add(low - 16, high - 16, value)
            for i in range(low, high):
                model[i] += value
        elif op == 1:
            mapping.assign(low - 16, high - 16, value)
            for i in range(low, high):
                model[i] = value
        else:
            mapping.erase(low - 16, high - 16)
            for i in range(low, high):
                model[i] = 0
        check_model(mapping, model)
        if step % 17 == 0:
            var copy = mapping.copy()
            copy.assign(-16, 16, 99)
            check_model(mapping, model)
            var clipped = mapping.clipped(low - 16, high - 16)
            var clipped_model = model.copy()
            for i in range(32):
                if i < low or i >= high:
                    clipped_model[i] = 0
            check_model(clipped, clipped_model)


def test_exhaustive_combination() raises:
    # Independently enumerate all length-four arrays over {-1,0,1}.
    for a in range(81):
        var left = IntervalMap[Int]()
        var va = List[Int]()
        var digits = a
        for i in range(4):
            var value = digits % 3 - 1
            digits //= 3
            va.append(value)
            left.assign(i, i + 1, value)
        for b in range(81):
            var right = IntervalMap[Int]()
            var vb = List[Int]()
            digits = b
            for i in range(4):
                var value = digits % 3 - 1
                digits //= 3
                vb.append(value)
                right.assign(i, i + 1, value)
            var combined = left.combined(right)
            assert_true(combined.validate())
            for i in range(4):
                assert_equal(combined.get(i), va[i] + vb[i])
                assert_equal(left.get(i), va[i])
                assert_equal(right.get(i), vb[i])
        var doubled = left.combined(left)
        for i in range(4):
            assert_equal(doubled.get(i), 2 * va[i])


def test_joins_identity_and_invalid() raises:
    var mapping = IntervalMap[Int]()
    mapping.add(0, 4, 2)
    mapping.add(2, 6, 3)
    assert_equal(len(mapping), 3)
    assert_equal(mapping.get(1), 2)
    assert_equal(mapping.get(2), 5)
    assert_equal(mapping.get(4), 3)
    mapping.add(2, 4, -5)
    assert_equal(len(mapping), 2)
    assert_false(mapping.contains(2))
    mapping.assign(0, 6, 7)
    assert_equal(len(mapping), 1)
    mapping.assign(2, 4, 0)
    assert_equal(len(mapping), 2)
    mapping.assign(2, 4, 7)
    assert_equal(len(mapping), 1)
    mapping.add(-100, 100, 0)
    mapping.add(3, 3, 100)
    mapping.erase(3, 3)
    mapping.assign(3, 3, 99)
    assert_equal(len(mapping), 1)
    assert_equal(mapping.get(-1), 0)
    assert_equal(mapping.get(6), 0)
    with assert_raises():
        mapping.add(9, 1, 0)
    with assert_raises():
        mapping.assign(9, 1, 2)
    with assert_raises():
        mapping.erase(9, 1)
    with assert_raises():
        _ = mapping.clipped(9, 1)
    assert_equal(mapping.get(3), 7)
    assert_equal(len(mapping.clipped(2, 2)), 0)
    var snapshot = mapping.segments()
    snapshot[0].value = 99
    snapshot[0].low = -99
    assert_equal(mapping.get(3), 7)
    assert_false(mapping.contains(-99))


struct TextAppend(IntervalValuePolicy):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(existing: String, incoming: String) -> String:
        return existing + incoming


def test_owned_noncommutative_values_and_endpoints() raises:
    var mapping = IntervalMap[String, TextAppend]()
    var value = String("A")
    var low = String("a")
    mapping.add(low, "f", value)
    value += "changed"
    low += "changed"
    mapping.add("c", "h", "B")
    assert_equal(mapping.get("b"), "A")
    assert_equal(mapping.get("c"), "AB")
    assert_equal(mapping.get("g"), "B")
    var copy = mapping.copy()
    var result = mapping.get("c")
    result += "changed"
    mapping.erase("a", "z")
    assert_equal(copy.get("c"), "AB")
    var other = IntervalMap[String, TextAppend]()
    other.assign("b", "g", "C")
    var combined = copy.combined(other)
    assert_equal(combined.get("c"), "ABC")
    var reverse = other.combined(copy)
    assert_equal(reverse.get("c"), "CAB")
    copy.assign("c", "f", "")
    assert_false(copy.contains("c"))
    assert_equal(combined.get("c"), "ABC")


def test_fractional_and_extreme_endpoints() raises:
    var mapping = IntervalMap[Float64]()
    mapping.add(0.25, 0.75, 2)
    mapping.add(0.5, 1.0, 3)
    assert_equal(mapping.get(0.25), 2)
    assert_equal(mapping.get(0.5), 5)
    assert_equal(mapping.get(0.75), 3)
    assert_equal(mapping.get(1.0), 0)
    comptime MAX = ((1 << 62) - 1) * 2 + 1
    comptime MIN = -MAX - 1
    var extremes = IntervalMap[Int]()
    extremes.add(MIN, MAX, 1)
    extremes.erase(-1, 1)
    assert_equal(extremes.get(MIN), 1)
    assert_equal(extremes.get(MAX), 0)
    assert_equal(extremes.segments()[1].high, MAX)


def test_default_policy_laws() raises:
    for a in [-9, 0, 11]:
        assert_equal(IntIntervalSum.combine(a, IntIntervalSum.identity()), a)
        assert_equal(IntIntervalSum.combine(IntIntervalSum.identity(), a), a)
        for b in [-9, 0, 11]:
            for c in [-9, 0, 11]:
                assert_equal(
                    IntIntervalSum.combine(IntIntervalSum.combine(a, b), c),
                    IntIntervalSum.combine(a, IntIntervalSum.combine(b, c)),
                )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
