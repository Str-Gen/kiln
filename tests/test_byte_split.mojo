from std.collections import ImmSpan
from std.testing import TestSuite, assert_equal
from datastructures import ByteRange, BytePredicate, split_bytes, split_bytes_if


struct EdgeDelimiter(BytePredicate):
    @staticmethod
    def matches[width: Int](c: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return c.eq(0) | c.eq(255) | c.eq(44)


def _model(
    data: ImmSpan[UInt8, _], compress: Bool, mixed: Bool
) -> List[ByteRange]:
    var out = List[ByteRange]()
    var start = 0
    var i = 0
    while i < len(data):
        var c = data[i]
        if c == 44 or (mixed and (c == 0 or c == 255)):
            out.append(ByteRange(start, i))
            i += 1
            while compress and i < len(data):
                var d = data[i]
                if d != 44 and not (mixed and (d == 0 or d == 255)):
                    break
                i += 1
            start = i
        else:
            i += 1
    out.append(ByteRange(start, len(data)))
    return out^


def _check[data_compressed: Bool](data: ImmSpan[UInt8, _]) raises:
    var single = _model(data, data_compressed, False)
    var mixed = _model(data, data_compressed, True)
    comptime for width in [1, 8, 16, 32, 64]:
        assert_equal(split_bytes[width, data_compressed](data, 44), single)
        assert_equal(
            split_bytes_if[width, data_compressed, EdgeDelimiter](data), mixed
        )


def test_empty_and_adjacent_fields() raises:
    var b = StringSpan(",a,,bc,,,").as_bytes()
    var pieces = split_bytes(b, 44)
    assert_equal(len(pieces), 7)
    assert_equal(pieces[0], ByteRange(0, 0))
    assert_equal(len(pieces[3]), 2)
    assert_equal(pieces[6], ByteRange(9, 9))
    var compact = split_bytes[8, True](b, 44)
    assert_equal(len(compact), 4)
    assert_equal(compact[2], ByteRange(4, 6))
    var empty = split_bytes(b[:0], 44)
    assert_equal(len(empty), 1)
    assert_equal(empty[0], ByteRange(0, 0))
    var whole = split_bytes(b, 0)
    assert_equal(whole[0], ByteRange(0, 9))
    var s = StringSpan(" \tcn\r\n vt\x0b").as_bytes()
    var words = split_bytes_if[8, True](s)
    assert_equal(len(words), 4)
    assert_equal(words[1], ByteRange(2, 4))
    assert_equal(words[2], ByteRange(7, 9))


def test_every_small_mask() raises:
    for size in range(10):
        for bits in range(1 << size):
            var data = List[UInt8]()
            for i in range(size):
                data.append(UInt8(44 if bits & (1 << i) else 65))
            _check[True](data)
            _check[False](data)


def test_offsets_and_cross_block_runs() raises:
    var data = List[UInt8](length=271, fill=44)
    for i in range(64, 130):
        data[i] = UInt8(0 if i % 2 else 255)
    data[8] = 77
    data[150] = 91
    for start in range(16):
        for length in range(256):
            var x = Span(data)[start : start + length]
            _check[True](x)
            _check[False](x)


def test_stdlib_shared_text_cases() raises:
    for text in [
        String(""),
        String("abc"),
        String(",,a,,bbb,,c,"),
        String("é,東京,β,🔥"),
        String("one,\x00,two"),
    ]:
        var pieces = StringSpan(text).split(",")
        var data = text.as_bytes()
        var got = split_bytes[16](data, 44)
        assert_equal(len(got), len(pieces))
        for i in range(len(pieces)):
            var part = got[i]
            assert_equal(
                String(from_utf8=data[part.start : part.stop]),
                String(pieces[i]),
            )


def test_offsets_are_owned() raises:
    var data: List[UInt8] = [255, 0, 45, 0, 255]
    var parts = split_bytes(data, 0)
    data.clear()
    assert_equal(len(parts), 3)
    assert_equal(parts[2], ByteRange(4, 5))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
