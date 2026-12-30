"""Compare both alphabets with a translation of the pinned whole-message codec."""
from std.base64 import b64encode, b64decode
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true
from datastructures import (
    Base64Alphabet,
    Base64Encoder,
    Base64Decoder,
    Base64Error,
    StreamProgress,
)
from base64_model import message


def _check[alphabet: Base64Alphabet](data: ImmSpan[UInt8, _]) raises:
    var expected = b64encode(data)
    var bytes = b64decode(expected)
    var encoded = List[UInt8](length=expected.byte_length(), fill=0)
    var s = Base64Encoder[alphabet]()
    var p = s.feed(data, MutSpan(encoded))
    assert_equal(p.read, len(data))
    var n = s.finish(MutSpan(encoded)[p.written :])
    assert_equal(n + p.written, len(encoded))
    for i in range(len(encoded)):
        var c = expected.as_bytes()[i]
        comptime if alphabet == Base64Alphabet.url:
            if c == 43:
                c = 45
            elif c == 47:
                c = 95
        assert_equal(encoded[i], c)
    var decoder = Base64Decoder[alphabet]()
    var output = List[UInt8](length=len(data), fill=0)
    var a = decoder.feed(ImmSpan(encoded), MutSpan(output))
    assert_equal(a.read, len(encoded))
    assert_equal(a.written, len(output))
    assert_equal(decoder.finish(MutSpan(output)[:0]), 0)
    assert_equal(output, bytes)


def test_both() raises:
    for n in range(260):
        var bytes = message(n)
        comptime for j in range(2):
            comptime alphabet = Base64Alphabet.standard if j == 0 else Base64Alphabet.url
            _check[alphabet](ImmSpan(bytes)[1 : 1 + n])
    for i in range(256):
        var bytes: List[UInt8] = [UInt8(i), 255, 251, 239]
        _check[Base64Alphabet.url](ImmSpan(bytes))


def _reject[alphabet: Base64Alphabet](text: StringSpan) raises:
    var decoder = Base64Decoder[alphabet]()
    var dst = List[UInt8](length=8, fill=0)
    var failed = False
    try:
        _ = decoder.feed(text.as_bytes(), MutSpan(dst))
    except e:
        assert_equal(e, Base64Error.invalid_byte(2, StreamProgress(2, 0)))
        failed = True
    assert_true(failed)


def test_reject_mixed() raises:
    _reject[Base64Alphabet.standard]("AA__")
    _reject[Base64Alphabet.standard]("AA--")
    _reject[Base64Alphabet.url]("AA++")
    _reject[Base64Alphabet.url]("AA//")


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
