"""Whole-message agreement, bounded output, grouping and exact diagnostics."""
from std.base64 import b64encode, b64decode
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import Base64Decoder, Base64Error, StreamProgress
from base64_model import message, decode


def test_reference() raises:
    for n in range(67):
        var bytes = message(n)
        var data = ImmSpan(bytes)[1 : 1 + n]
        var encoded = b64encode(data)
        var expected = b64decode(encoded)
        assert_equal(len(expected), n)
        for cut in range(encoded.byte_length() + 1):
            for space in [1, 2, 3, 4, 9]:
                assert_equal(decode(encoded.as_bytes(), cut, space), expected)


def _bad(text: StringSpan, expected: Base64Error) raises:
    var stream = Base64Decoder()
    var buf = List[UInt8](length=20, fill=254)
    var failed = False
    try:
        _ = stream.feed(text.as_bytes(), MutSpan(buf))
        _ = stream.finish(MutSpan(buf))
    except e:
        assert_equal(e, expected)
        failed = True
    assert_true(failed)
    assert_true(stream.closed())
    with assert_raises():
        _ = stream.finish(MutSpan(buf))


def test_malformed() raises:
    _bad("=", Base64Error.invalid_padding(0, StreamProgress(0, 0)))
    _bad("A===", Base64Error.invalid_padding(1, StreamProgress(1, 0)))
    _bad("AA=x", Base64Error.invalid_padding(3, StreamProgress(3, 0)))
    _bad("AA==x", Base64Error.invalid_padding(4, StreamProgress(4, 1)))
    _bad("AA===", Base64Error.invalid_padding(4, StreamProgress(4, 1)))
    _bad("AB==", Base64Error.noncanonical(1, StreamProgress(2, 0)))
    _bad("AAB=", Base64Error.noncanonical(2, StreamProgress(3, 0)))
    _bad("YQ=", Base64Error.incomplete(3))
    _bad("Zg", Base64Error.incomplete(2))
    _bad("f", Base64Error.incomplete(1))
    _bad("Zm9v!", Base64Error.invalid_byte(4, StreamProgress(4, 3)))
    _bad("Zm 9v", Base64Error.invalid_byte(2, StreamProgress(2, 0)))
    _bad("é", Base64Error.invalid_byte(0, StreamProgress(0, 0)))


def test_progress_across_chunks() raises:
    var stream = Base64Decoder()
    var buf = List[UInt8](length=4, fill=254)
    var first = stream.feed("Zm9v".as_bytes(), MutSpan(buf)[:1])
    assert_equal(first, StreamProgress(4, 1))
    var copy = stream.copy()
    var failed = False
    try:
        _ = stream.feed("A!".as_bytes(), MutSpan(buf)[1:])
    except e:
        assert_equal(e, Base64Error.invalid_byte(5, StreamProgress(1, 2)))
        failed = True
    assert_true(failed)
    assert_equal(String(from_utf8=ImmSpan(buf)[:3]), String("foo"))
    assert_equal(buf[3], 254)
    assert_equal(copy.finish(MutSpan(buf)), 2)
    assert_true(copy.closed())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
