"""Time 128-bit ASCII conversion with and without caller-owned buffers."""

from std.benchmark import keep
from std.memory import bitcast
from std.os import abort
from datastructures import integer_string, format_integer, parse_integer
from timing import header, measure


def _draw(mut state: UInt64) -> UInt128:
    state = state * 6364136223846793005 + 1442695040888963407
    var u = UInt128(state) << 64
    state = state * 6364136223846793005 + 1442695040888963407
    return u | UInt128(state)


def _read[d: DType](data: List[String], base: Int, work: StringSpan):
    comptime for w in [1, 8, 16, 32]:

        def batch(i: Int) {imm data, imm base} -> Int:
            var checksum = UInt64(0)
            for s in data:
                try:
                    var (x, n) = parse_integer[d, w](s.as_bytes()[1:], base)
                    var u = bitcast[.uint128](x)
                    checksum += UInt64(u) + UInt64(u >> 64) + UInt64(n)
                except e:
                    if case .out_of_range(k) = e:
                        checksum += UInt64(k)
                    else:
                        abort("unexpected prefix")
            return Int(checksum & 0xFFFFFFFF)

        measure(work, base, String("w", w), 4, batch)


def _run[d: DType](base: Int, prefix: StringSpan) raises:
    var values = List[Scalar[d]](capacity=1025)
    var fields = List[String](capacity=1025)
    var padded = List[String](capacity=1025)
    var overflow = List[String](capacity=1025)
    var s = UInt64(20261230)
    for _ in range(1025):
        var x = bitcast[d](_draw(s))
        values.append(x)
        var digits = integer_string(x, base)
        fields.append(String("@", digits, "?"))
        if base == 10:
            var neg = Int(digits.as_bytes()[0] == 45)
            # SAFETY: the string contains only a sign and ASCII digits.
            var body = StringSpan(unsafe_from_utf8=digits.as_bytes()[neg:])
            padded.append(
                String("@-" if neg else "@", String("0") * 37, body, "?")
            )
            overflow.append(String("@", digits, String("0") * 97, "?"))

    var buffer = Array[UInt8, 130](fill=0)
    comptime for w in [1, 8, 16, 32]:

        def bounded(i: Int) {imm values, imm base, mut buffer} -> Int:
            var checksum = 0
            try:
                for x in values:
                    var n = format_integer[w](x, Span(buffer)[1:], base)
                    keep(buffer)
                    checksum += n + Int(buffer[1]) + 3 * Int(buffer[n])
            except:
                abort("write")
            return checksum

        def owned(i: Int) {imm values, imm base} -> Int:
            var checksum = 0
            try:
                for x in values:
                    var text = integer_string[w](x, base)
                    keep(text)
                    var bytes = text.as_bytes()
                    checksum += (
                        len(bytes)
                        + Int(bytes[0])
                        + 3 * Int(bytes[len(bytes) - 1])
                    )
            except:
                abort("string")
            return checksum

        measure(String(prefix, "-write"), base, String("w", w), 4, bounded)
        measure(String(prefix, "-owned"), base, String("w", w), 4, owned)
    _read[d](fields, base, String(prefix, "-parse"))
    if base == 10:
        _read[d](padded, base, String(prefix, "-zeros"))
        _read[d](overflow, base, String(prefix, "-overflow"))


def main() raises:
    header()
    for b in [2, 7, 10, 16, 36]:
        _run[.int128](b, "signed")
        _run[.uint128](b, "unsigned")
