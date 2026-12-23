from std.sys import simd_width_of
from std.testing import TestSuite, assert_equal
from datastructures import MT19937


def _check_boundaries[width: Int](seed: UInt32) raises:
    var engine = MT19937(seed)

    var sentinel = UInt32(0xE2A4871C)
    for skip in [0, 1, 225, 226, 227, 396, 397, 622, 623, 624, 625, 1247]:
        engine.seed(seed)
        engine.discard(UInt64(skip))
        var scalar = engine.copy()
        for count in [
            0,
            1,
            width - 1,
            width,
            width + 1,
            19,
            623,
            624,
            625,
            1901,
        ]:
            var dest = List[UInt32](length=count + 3, fill=sentinel)
            engine.fill[width](Span(dest)[1 : count + 1])
            assert_equal(dest[0], sentinel)
            assert_equal(dest[count + 1], sentinel)
            assert_equal(dest[count + 2], sentinel)
            for i in range(count):
                assert_equal(UInt64(dest[i + 1]), scalar.next_word())
            assert_equal(engine.next_word(), scalar.next_word())
            engine.discard(123)
            scalar.discard(123)


def test_offset_spans_and_state_advancement() raises:
    for seed in [UInt32(0), UInt32(1), UInt32(5489), UInt32.max]:
        comptime for width in [1, 2, 4, 8, 16, 32, 64, 128, 256]:
            _check_boundaries[width](seed)
    _check_boundaries[simd_width_of[UInt32]()](20261223)


def test_default_fill_and_copy() raises:
    var engine = MT19937()
    var empty = List[UInt32]()
    engine.fill(Span(empty))
    var words = Array[UInt32, 625](fill=0)
    engine.fill(Span(words))
    assert_equal(words[0], UInt32(3499211612))
    assert_equal(words[1], UInt32(581869302))
    var copy = engine.copy()
    var second = Array[UInt32, 625](fill=0)
    engine.fill[1](Span(words))
    copy.fill[simd_width_of[UInt32]()](Span(second))
    for k in range(625):
        assert_equal(words[k], second[k])
    assert_equal(engine.next_word(), copy.next_word())


def test_each_initial_cursor() raises:
    comptime width = simd_width_of[UInt32]()
    var reference = MT19937(64721)
    for _ in range(625):
        var engine = reference.copy()
        var scalar = reference.copy()
        var chunk = Array[UInt32, 639](fill=0)
        engine.fill[width](Span(chunk))
        for word in chunk:
            assert_equal(UInt64(word), scalar.next_word())
        assert_equal(engine.next_word(), scalar.next_word())
        _ = reference.next_word()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
