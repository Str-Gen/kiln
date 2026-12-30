"""Time complete, shifted byte windows and include the final transition."""
from std.base64 import b64encode
from std.benchmark import keep
from std.collections import ImmSpan, MutSpan
from std.testing import assert_equal
from datastructures import (
    Base64Encoder,
    Base64Decoder,
    Base64Alphabet,
    ByteTransform,
)
from value_timing import header, measure


def _run[
    S: ByteTransform & Movable & Deinitable
](
    var stream: S, src: ImmSpan[UInt8, _], dest: MutSpan[UInt8, _]
) raises -> UInt64:
    var p = stream.feed(src, dest)
    var n = p.written + stream.finish(dest[p.written :])
    if p.read != len(src) or n != len(dest) or not stream.closed():
        raise Error("incomplete conversion")
    keep(dest)
    var h = UInt64(n) * 257 + UInt64(dest[0])
    h = h * 257 + UInt64(dest[n // 2])
    return h * 257 + UInt64(dest[n - 1])


def _case[
    mode: Int, w: Int
](n: Int, src: ImmSpan[UInt8, _], expected: ImmSpan[UInt8, _]) raises:
    comptime a = Base64Alphabet.url if mode >= 2 else Base64Alphabet.standard
    var buffer = List[UInt8](length=len(expected) + 2, fill=0)
    var dest = MutSpan(buffer)[1 : len(expected) + 1]

    def run() raises {src, mut dest} -> UInt64:
        comptime if mode % 2 == 0:
            return _run(Base64Encoder[a, mode == 0, w](), src, dest)
        else:
            return _run(Base64Decoder[a, mode == 3, w](), src, dest)

    _ = run()
    for i in range(len(expected)):
        assert_equal(dest[i], expected[i])
    var reps = max(2, 8192 // n)
    for sample in range(-2, 7):
        measure(mode, n, w, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [1, 23, 49, 1025, 65539]:
        var data = List[UInt8](length=n + 2, fill=0)
        for i in range(n):
            data[i + 1] = UInt8((179 * i + i // 5 + 11) % 256)
        var raw = ImmSpan(data)[1 : n + 1]
        var encoded = b64encode(raw)
        comptime for j in range(2):
            var wire = List[UInt8](capacity=encoded.byte_length() + 1)
            wire.append(0)
            for c in encoded.as_bytes():
                var byte = c
                comptime if j == 1:
                    if c == 61:
                        break
                    if c == 43:
                        byte = 45
                    elif c == 47:
                        byte = 95
                wire.append(byte)
            var text = ImmSpan(wire)[1:]
            comptime for w in [1, 2, 4, 8, 16]:
                _case[2 * j, w](n, raw, text)
                _case[2 * j + 1, w](n, text, raw)
