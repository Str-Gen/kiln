"""Standard encoding agrees with the pinned stdlib, even across tiny windows."""
from std.base64 import b64encode
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import Base64Encoder
from base64_model import message, encode


def test_reference() raises:
    for n in range(67):
        var bytes = message(n)
        var data = ImmSpan(bytes)[1 : 1 + n]
        var expected = b64encode(data)
        for cut in range(n + 1):
            for space in [1, 2, 3, 4, 5, 16]:
                var result = encode(data, cut, space)
                assert_equal(String(from_utf8=ImmSpan(result)), expected)


def test_all_bytes() raises:
    var bytes = List[UInt8]()
    for i in range(256):
        bytes.append(UInt8(i))
    var expected = b64encode(ImmSpan(bytes))
    var actual = encode(ImmSpan(bytes), 127, 1)
    assert_equal(String(from_utf8=ImmSpan(actual)), expected)


def test_pending_and_copies() raises:
    var s = Base64Encoder()
    var outbuf = List[UInt8](length=4, fill=0)
    var p = s.feed("foo".as_bytes(), MutSpan(outbuf)[:1])
    assert_equal(p.read, 3)
    assert_equal(p.written, 1)
    var t = s.copy()
    assert_equal(s.finish(MutSpan(outbuf)[:0]), 0)
    assert_false(s.closed())
    with assert_raises():
        _ = s.feed("X".as_bytes(), MutSpan(outbuf))
    assert_equal(s.finish(MutSpan(outbuf)[1:]), 3)
    assert_equal(String(from_utf8=ImmSpan(outbuf)), String("Zm9v"))
    with assert_raises():
        _ = s.finish(MutSpan(outbuf))
    assert_equal(t.finish(MutSpan(outbuf)), 3)
    assert_equal(String(from_utf8=ImmSpan(outbuf)[:3]), String("m9v"))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
