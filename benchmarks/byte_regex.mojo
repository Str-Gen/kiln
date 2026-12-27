"""Byte expressions over shifted log records, with prebuilt queries."""
from std.benchmark import keep
from std.collections import ImmSpan
from datastructures import ByteRegex
from value_timing import header, measure


def _run(n: Int) raises:
    var block = StringSpan("id:abc-k123456:-aa-").as_bytes()
    var raw = List[UInt8](length=n + 1, fill=0)
    for i in range(n):
        raw[i + 1] = block[i % len(block)]
    var data = ImmSpan(raw)[1:]
    var whole = ByteRegex("^[a-z0-9:-]+$")
    var token = ByteRegex("k[0-9]+|id:[a-z]+")
    var label = ByteRegex("id:abc")
    var missing = ByteRegex("[a-z]+#[0-9]+")
    var repl = StringSpan("#").as_bytes()
    var pattern = List[UInt8]()
    var atom = StringSpan("(a|b)c?").as_bytes()
    for _ in range(n // 7):
        pattern.extend(atom)

    def build() raises {pattern} -> UInt64:
        var rx = ByteRegex(pattern)
        keep(rx)
        return UInt64(len(pattern))

    def full() raises {whole, data} -> UInt64:
        return UInt64(whole.full_match(data))

    def early() raises {token, data} -> UInt64:
        return UInt64(token.find_first(data).value().stop)

    def fail() raises {missing, data} -> UInt64:
        return UInt64(Bool(missing.find_first(data)))

    def repeated() raises {token, data} -> UInt64:
        var hits = token.find_all(data)
        keep(hits)
        return UInt64(len(hits) + hits[len(hits) - 1].stop)

    def replace() raises {token, data, repl} -> UInt64:
        var out = token.replace(data, repl)
        keep(out)
        return UInt64(len(out)) + UInt64(out[len(out) // 2])

    def literal() raises {label, data} -> UInt64:
        var hits = label.find_all(data)
        keep(hits)
        return UInt64(len(hits) + hits[len(hits) - 1].stop)

    for sample in range(-2, 7):
        measure(0, n, 1, sample, build)
        measure(1, n, 1, sample, full)
        measure(2, n, 1, sample, early)
        measure(3, n, 1, sample, fail)
        measure(4, n, 1, sample, repeated)
        measure(5, n, 1, sample, replace)
        measure(6, n, 1, sample, literal)


def main() raises:
    header()
    for n in [37, 1027, 8195]:
        _run(n)
