"""Durable bitset contracts checked against an unpacked Boolean model."""
from std.testing import assert_equal, assert_raises, TestSuite
from datastructures import DynamicBitSet


def check(bits: DynamicBitSet, model: List[Bool]) raises:
    assert_equal(len(bits), len(model))
    var count = 0
    for i in range(len(model)):
        assert_equal(bits.test(i), model[i])
        count += Int(model[i])
    assert_equal(bits.count(), count)
    assert_equal(bits.any(), count != 0)
    assert_equal(bits.all(), count == len(model))
    # White-box check of the representation invariant, including empty storage.
    assert_equal(len(bits._words), len(model) // 64 + Int(len(model) % 64 != 0))
    if len(model) % 64 != 0:
        assert_equal(
            bits._words[len(bits._words) - 1] >> UInt64(len(model) % 64),
            UInt64(0),
        )


def test_boundaries_and_shifts() raises:
    for n in [0, 1, 2, 63, 64, 65, 127, 128, 129, 193]:
        var bits = DynamicBitSet(n)
        var model = List[Bool]()
        for i in range(n):
            var value = i % 3 != 1
            model.append(value)
            bits.set(i, value)
        check(bits, model)
        for amount in [0, 1, 2, 63, 64, 65, 127, 128, 129, 193, 1000000]:
            var left = bits << amount
            var right = bits >> amount
            var lm = List[Bool]()
            var rm = List[Bool]()
            for i in range(n):
                lm.append(i >= amount and model[i - amount])
                rm.append(i + amount < n and model[i + amount])
            check(left, lm)
            check(right, rm)
            check(bits, model)
        var inverse = ~bits
        var inverse_model = List[Bool]()
        for i in range(n):
            inverse_model.append(not model[i])
        check(inverse, inverse_model)
        inverse.flip_all()
        check(inverse, model)
        bits.set_all()
        assert_equal(bits.count(), n)
        assert_equal(bits.all(), True)
        bits.reset_all()
        assert_equal(bits.count(), 0)
        assert_equal(len(bits), n)


def test_resize_matrix() raises:
    for n in [0, 1, 63, 64, 65, 127, 128, 129, 257]:
        for m in [0, 1, 63, 64, 65, 127, 128, 129, 257]:
            for fill in [False, True]:
                var bits = DynamicBitSet(n, True)
                for i in range(0, n, 3):
                    bits.reset(i)
                var saved = bits.copy()
                bits.resize(m, fill)
                var model = List[Bool]()
                for i in range(m):
                    model.append(i % 3 != 0 if i < n else fill)
                check(bits, model)
                # Shrink then regrow must not resurrect discarded bits.
                bits.resize(0)
                bits.resize(n)
                assert_equal(bits.count(), 0)
                assert_equal(saved.count(), n - (n + 2) // 3)


def test_exhaustive_boolean_operations() raises:
    for n in range(6):
        for a in range(1 << n):
            for b in range(1 << n):
                var lhs = DynamicBitSet(n)
                var rhs = DynamicBitSet(n)
                var am = List[Bool]()
                var om = List[Bool]()
                var xm = List[Bool]()
                for i in range(n):
                    var av = (a & (1 << i)) != 0
                    var bv = (b & (1 << i)) != 0
                    lhs.set(i, av)
                    rhs.set(i, bv)
                    am.append(av and bv)
                    om.append(av or bv)
                    xm.append(av != bv)
                var intersection = lhs & rhs
                var union = lhs | rhs
                var difference = lhs ^ rhs
                check(intersection, am)
                check(union, om)
                check(difference, xm)
                var same = lhs & lhs
                assert_equal(same.count(), lhs.count())
                var cancelled = lhs ^ lhs
                assert_equal(cancelled.count(), 0)


def test_deterministic_sequences() raises:
    var bits = DynamicBitSet()
    var model = List[Bool]()
    var state = UInt64(20260930)
    for step in range(6000):
        state = state * 6364136223846793005 + 1442695040888963407
        var op = Int((state >> 32) % 10)
        var arg = Int((state >> 16) % 300)
        var value = (state & 1) != 0
        if op == 0:
            bits.resize(arg, value)
            var replacement = List[Bool]()
            for i in range(arg):
                replacement.append(model[i] if i < len(model) else value)
            model = replacement^
        elif op <= 3 and len(model) != 0:
            var i = arg % len(model)
            if op == 1:
                bits.set(i, value)
                model[i] = value
            elif op == 2:
                bits.reset(i)
                model[i] = False
            else:
                bits.flip(i)
                model[i] = not model[i]
        elif op == 4:
            bits.flip_all()
            for i in range(len(model)):
                model[i] = not model[i]
        elif op == 5 or op == 6:
            var shifted = List[Bool]()
            for i in range(len(model)):
                var source = i - arg if op == 5 else i + arg
                shifted.append(
                    source >= 0 and source < len(model) and model[source]
                )
            if op == 5:
                bits.shift_left(arg)
            else:
                bits.shift_right(arg)
            model = shifted^
        else:
            var other = DynamicBitSet(len(model))
            for i in range(len(model)):
                other.set(i, (i + step) % 7 < 3)
            if op == 7:
                bits = bits & other
            elif op == 8:
                bits = bits | other
            else:
                bits = bits ^ other
            for i in range(len(model)):
                var v = (i + step) % 7 < 3
                if op == 7:
                    model[i] = model[i] and v
                elif op == 8:
                    model[i] = model[i] or v
                else:
                    model[i] = model[i] != v
        check(bits, model)


def test_invalid_arguments() raises:
    with assert_raises():
        var invalid = DynamicBitSet(-1)
    var bits = DynamicBitSet(65, True)
    for i in [-1, 65, 1000000]:
        with assert_raises():
            _ = bits.test(i)
        with assert_raises():
            bits.set(i)
        with assert_raises():
            bits.reset(i)
        with assert_raises():
            bits.flip(i)
    with assert_raises():
        bits.resize(-1)
    with assert_raises():
        bits.shift_left(-1)
    with assert_raises():
        bits.shift_right(-1)
    var other = DynamicBitSet(64)
    with assert_raises():
        var result = bits & other
    with assert_raises():
        var result = bits | other
    with assert_raises():
        var result = bits ^ other
    assert_equal(len(bits), 65)
    assert_equal(bits.count(), 65)
    var empty = DynamicBitSet()
    with assert_raises():
        _ = empty.test(0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
