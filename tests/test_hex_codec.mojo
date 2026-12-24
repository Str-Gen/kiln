from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import HexError, hex_encode, hex_decode


def test_all_byte_pairs() raises:
    var payload = List[UInt8](capacity=131072)
    var expected = String()
    for i in range(65536):
        payload.append(UInt8(i >> 8))
        payload.append(UInt8(i))
        var digits = hex(UInt16(i), prefix="")
        for _ in range(4 - digits.byte_length()):
            expected += "0"
        expected += digits
    var upper = expected.upper()
    comptime for width in [1, 2, 4, 8, 16, 32]:
        assert_equal(hex_encode[width](payload), expected)
        assert_equal(hex_encode[width, True](payload), upper)
        assert_equal(hex_decode[width](expected.as_bytes()), payload)
        assert_equal(hex_decode[width](upper.as_bytes()), payload)


def test_offset_round_trips() raises:
    var raw = List[UInt8]()
    for i in range(192):
        raw.append(UInt8(173 * i + 41))
    for offset in range(8):
        for size in range(99):
            var data = Span(raw)[offset : offset + size]
            var scalar = hex_encode(data)
            var padded = String(".") + scalar + "q"
            var text = padded.as_bytes()[1 : 1 + 2 * size]
            comptime for width in [1, 8, 16, 32]:
                assert_equal(hex_encode[width](data), scalar)
                var result = hex_decode[width](text)
                assert_equal(len(result), size)
                for i in range(size):
                    assert_equal(result[i], raw[i + offset])


def test_mixed_case_and_invalid_positions() raises:
    var mixed = StringSpan("aF09BcDe00").as_bytes()
    var expected: List[UInt8] = [175, 9, 188, 222, 0]
    assert_equal(hex_decode(mixed), expected)
    var chars = List[UInt8](length=135, fill=97)
    chars[131] = 255
    for i in range(131):
        chars[1 + i] = 47
        comptime for width in [1, 2, 4, 8, 16, 32]:
            with assert_raises(error=HexError.invalid_digit(i)):
                _ = hex_decode[width](Span(chars)[1:134])
        chars[1 + i] = 97


def test_byte_alphabet() raises:
    var buf = List[UInt8](length=64, fill=48)
    for i in range(256):
        buf[55] = UInt8(i)
        if 48 <= i <= 57 or 65 <= i <= 70 or 97 <= i <= 102:
            var got = hex_decode[32](buf)
            assert_equal(got[27], UInt8(i - 48 if i < 58 else (i & 31) + 9))
        else:
            with assert_raises(error=HexError.invalid_digit(55)):
                _ = hex_decode[32](buf)


def test_odd_length_and_input_ownership() raises:
    var raw = List[UInt8](length=101, fill=49)
    for n in range(1, 102, 2):
        with assert_raises(error=HexError.incomplete_byte(n - 1)):
            _ = hex_decode[16](Span(raw)[:n])
    raw[100] = 0
    with assert_raises(error=HexError.invalid_digit(100)):
        _ = hex_decode[32](raw)
    var encoded = hex_encode[32](raw)
    var decoded = hex_decode[32](encoded.as_bytes())
    raw[0] = 255
    assert_equal(decoded[0], UInt8(49))
    assert_equal(encoded.as_bytes()[0], UInt8(51))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
