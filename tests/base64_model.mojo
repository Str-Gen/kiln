"""Exercise split input and short disjoint output windows."""
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal, assert_true
from datastructures import Base64Encoder, Base64Decoder


def message(n: Int) -> List[UInt8]:
    var data = List[UInt8](capacity=n + 2)
    for i in range(n + 2):
        data.append(UInt8((i * 179 + i // 5 + 11) % 256))
    return data^


def encode(data: ImmSpan[UInt8, _], cut: Int, space: Int) raises -> List[UInt8]:
    var stream = Base64Encoder()
    var dst = List[UInt8](length=space + 2, fill=250)
    var outbuf = MutSpan(dst)[1 : 1 + space]
    var result = List[UInt8]()
    var pos = 0
    for end in [cut, len(data)]:
        var pause = stream.feed(data[pos:end], outbuf[:0])
        assert_equal(pause.read + pause.written, 0)
        while pos < end:
            var got = stream.feed(data[pos:end], outbuf)
            assert_true(got.read + got.written > 0)
            assert_true(got.read <= end - pos and got.written <= space)
            result.extend(outbuf[: got.written])
            pos += got.read
        var drain = stream.feed(data[pos:pos], outbuf)
        result.extend(outbuf[: drain.written])
    assert_equal(stream.finish(outbuf[:0]), 0)
    while not stream.closed():
        var n = stream.finish(outbuf)
        assert_true(n > 0 or stream.closed())
        result.extend(outbuf[:n])
    assert_equal(dst[0], 250)
    assert_equal(dst[1 + space], 250)
    return result^


def decode(data: ImmSpan[UInt8, _], cut: Int, space: Int) raises -> List[UInt8]:
    var stream = Base64Decoder()
    var dst = List[UInt8](length=space + 2, fill=250)
    var outbuf = MutSpan(dst)[1 : 1 + space]
    var result = List[UInt8]()
    var pos = 0
    for end in [cut, len(data)]:
        var pause = stream.feed(data[pos:end], outbuf[:0])
        assert_equal(pause.read + pause.written, 0)
        while pos < end:
            var got = stream.feed(data[pos:end], outbuf)
            assert_true(got.read + got.written > 0)
            assert_true(got.read <= end - pos and got.written <= space)
            result.extend(outbuf[: got.written])
            pos += got.read
    assert_equal(stream.finish(outbuf[:0]), 0)
    while not stream.closed():
        var n = stream.finish(outbuf)
        assert_true(n > 0 or stream.closed())
        result.extend(outbuf[:n])
    assert_equal(dst[0], 250)
    assert_equal(dst[1 + space], 250)
    return result^
