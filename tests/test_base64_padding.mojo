"""No padding, complete padding and every discarded-bit pattern."""
from std.base64 import b64encode
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from datastructures import (
    Base64Decoder,
    Base64Alphabet,
    Base64Error,
    StreamProgress,
)
from base64_model import message, convert


def _check[alphabet: Base64Alphabet]() raises:
    for n in range(70):
        var bytes = message(n)
        var data = ImmSpan(bytes)[1 : 1 + n]
        var expected = b64encode(data)
        var encoded = convert[False, alphabet, True](data, n // 2, 1)
        assert_equal(len(encoded), (n * 8 + 5) // 6)
        for i in range(len(encoded)):
            var c = expected.as_bytes()[i]
            comptime if alphabet == Base64Alphabet.url:
                if c == 43:
                    c = 45
                elif c == 47:
                    c = 95
            assert_equal(encoded[i], c)
        for cut in range(len(encoded) + 1):
            var decoded = convert[True, alphabet, True](
                ImmSpan(encoded), cut, 1 + cut % 4
            )
            assert_equal(len(decoded), n)
            for i in range(n):
                assert_equal(decoded[i], data[i])
        while len(encoded) % 4:
            encoded.append(61)
        var padded = convert[True, alphabet, True](
            ImmSpan(encoded), 1 if n else 0, 1
        )
        assert_equal(len(padded), n)
        for i in range(n):
            assert_equal(padded[i], data[i])


def test_windows() raises:
    _check[Base64Alphabet.standard]()
    _check[Base64Alphabet.url]()


def test_discarded_bits() raises:
    var alphabet = String(
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    )
    for length in [2, 3]:
        for i in range(64):
            var input = List[UInt8](length=length, fill=65)
            input[length - 1] = alphabet.as_bytes()[i]
            var decoder = Base64Decoder[allow_unpadded=True]()
            var buf = List[UInt8](length=3, fill=254)
            var p = decoder.feed(ImmSpan(input), MutSpan(buf))
            assert_equal(p.written, 0)
            var ok = i % (16 if length == 2 else 4) == 0
            var failed = False
            var n = 0
            try:
                n = decoder.finish(MutSpan(buf))
            except e:
                assert_equal(
                    e,
                    Base64Error.noncanonical(length - 1, StreamProgress(0, 0)),
                )
                failed = True
            assert_equal(failed, not ok)
            assert_equal(n, length - 1 if ok else 0)
            assert_true(decoder.closed())


def test_partial_padding() raises:
    for text in [String("A"), String("Zg="), String("AAAAA")]:
        var decoder = Base64Decoder[allow_unpadded=True]()
        var buf = List[UInt8](length=6, fill=0)
        _ = decoder.feed(text.as_bytes(), MutSpan(buf))
        with assert_raises():
            _ = decoder.finish(MutSpan(buf))


def _groups[w: Int, a: Base64Alphabet, bare: Bool]() raises:
    for n in range(133):
        var bytes = message(n)
        var data = ImmSpan(bytes)[1 : 1 + n]
        var scalar = convert[False, a, bare](data, n, 7)
        for size in [4 * w - 1, 4 * w, 4 * w + 1, 257]:
            var encoded = convert[False, a, bare, w](data, n // 3, size)
            assert_equal(encoded, scalar)
            var decoded = convert[True, a, bare, w](
                ImmSpan(encoded), len(encoded) // 3, size
            )
            assert_equal(len(decoded), n)
            for i in range(n):
                assert_equal(decoded[i], data[i])


def test_group_widths() raises:
    comptime for j in range(5):
        comptime w = 1 << j
        _groups[w, Base64Alphabet.standard, False]()
        _groups[w, Base64Alphabet.url, True]()


def test_invalid_lane() raises:
    var input = List[UInt8](length=130, fill=65)
    var output = List[UInt8](length=102, fill=0)
    for i in range(128):
        input[i + 1] = 255
        var decoder = Base64Decoder[width=16]()
        var failed = False
        try:
            _ = decoder.feed(ImmSpan(input)[1:129], MutSpan(output)[1:])
        except e:
            assert_equal(
                e, Base64Error.invalid_byte(i, StreamProgress(i, (i // 4) * 3))
            )
            failed = True
        assert_true(failed)
        input[i + 1] = 65


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
