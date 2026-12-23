from std.collections import BitSet
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import DynamicBitSet


def _edit(mut b: DynamicBitSet, lo: Int, hi: Int, op: Int) raises:
    if op == 0:
        b.set_range(lo, hi)
    elif op == 1:
        b.reset_range(lo, hi)
    elif op == 2:
        b.flip_range(lo, hi)
    else:
        b.set_range(lo, hi, False)


def _assert_model(bits: DynamicBitSet, model: List[Bool]) raises:
    assert_equal(len(bits), len(model))
    var total = 0
    for i in range(len(model)):
        assert_equal(bits.test(i), model[i])
        total += Int(model[i])
    assert_equal(bits.count(), total)
    if len(model) % 64:
        assert_equal(
            bits._words[len(model) // 64] >> UInt64(len(model) % 64), UInt64(0)
        )


def test_every_endpoint() raises:
    for n in [0, 1, 2, 7, 63, 64, 65, 127, 128, 129, 193]:
        var base = DynamicBitSet(n)
        var model = List[Bool](capacity=n)
        for i in range(n):
            base.set(i, i % 3 == 0)
            model.append(i % 3 == 0)
        for lo in range(n + 1):
            for hi in range(lo, n + 1):
                for op in range(3):
                    var b = base.copy()
                    var expected = model.copy()
                    for i in range(lo, hi):
                        expected[i] = not model[i] if op == 2 else op == 0
                    _edit(b, lo, hi, op)
                    _assert_model(b, expected)
        _assert_model(base, model)


def test_overlapping_edits_and_storage() raises:
    comptime N = 4099
    var b = DynamicBitSet(N)
    var fixed = BitSet[N]()
    var model = List[Bool](length=N, fill=False)
    var capacity = b._words.capacity()
    var s = UInt64(1501)
    for step in range(1024):
        s = s * 6364136223846793005 + 1442695040888963407
        var a = Int((s >> 32) % (N + 1))
        var z = Int((s & 0xFFFFFFFF) % (N + 1))
        var lo = min(a, z)
        var hi = max(a, z)
        var op = step % 4
        _edit(b, lo, hi, op)
        for i in range(lo, hi):
            if op == 0:
                fixed.set(i)
            elif op == 2:
                fixed.toggle(i)
            else:
                fixed.clear(i)
            model[i] = fixed.test(i)
        _assert_model(b, model)
        assert_equal(b._words.capacity(), capacity)
        assert_equal(b.count(), len(fixed))


def test_reject_before_write() raises:
    var b = DynamicBitSet(129)
    b.set(64)
    var before = b._words.copy()
    for pair in [
        (Int.min, 0),
        (-1, 45),
        (0, -1),
        (65, 64),
        (0, 130),
        (130, 130),
        (0, Int.max),
    ]:
        for op in range(4):
            with assert_raises():
                _edit(b, pair[0], pair[1], op)
            assert_equal(b._words, before)


def test_vector_alignment_and_tails() raises:
    from std.sys import simd_width_of

    comptime widths = [1, 2, 4, 8, simd_width_of[DType.uint64]()]
    var seed = UInt64(1501)
    for words in range(34):
        for offset in range(8):
            var n = (words + offset + 2) * 64 + 29
            var b = DynamicBitSet(n)
            for i in range(len(b._words) - 1):
                seed = seed * 6364136223846793005 + 1442695040888963407
                b._words[i] = seed
            for shift in [0, 1, 7, 63]:
                var lo = offset * 64 + shift
                var hi = lo + words * 64 + Int(seed % 64)
                for op in range(4):
                    var expected = b.copy()
                    _edit(expected, lo, hi, op)
                    comptime for p in range(len(widths)):
                        comptime w = widths[p]
                        var actual = b.copy()
                        if op == 0:
                            actual.set_range[w](lo, hi)
                        elif op == 1:
                            actual.reset_range[w](lo, hi)
                        elif op == 2:
                            actual.flip_range[w](lo, hi)
                        else:
                            actual.set_range[w](lo, hi, False)
                        assert_equal(actual._words, expected._words)
    var empty = DynamicBitSet()
    empty.flip_range[8](0, 0)
    with assert_raises():
        empty.set_range[8](0, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
