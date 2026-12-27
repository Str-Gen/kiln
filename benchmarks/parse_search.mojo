"""Materialize ranges and rewritten bytes for sparse and dense grammars."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import (
    ByteRange,
    ByteBetween,
    byte_repeat,
    parse_search,
    parse_matches,
    parse_split,
    parse_replace,
    parse_transform,
)
from value_timing import header, measure


def _count(hit: ByteRange) raises -> List[UInt8]:
    return [UInt8(48 + len(hit))]


def _run(n: Int) raises:
    var input = String("!") + "log123..45;" * n
    var data = input.as_bytes()[1:]
    var sparse = String("!") + "a" * (11 * n) + "0"
    var tail = sparse.as_bytes()[1:]
    var digit = ByteBetween(48, 57)
    var number = byte_repeat(digit.copy(), minimum=1)
    assert_equal(len(parse_matches(number, data)), 2 * n)
    assert_equal(len(parse_split(number, data)), 2 * n + 1)
    assert_equal(parse_search(digit, tail).value().start, 11 * n)

    def sparse_one() raises {digit, tail} -> UInt64:
        keep(tail)
        var r = parse_search(digit, tail)
        keep(r)
        return UInt64(r.value().start)

    def find() raises {number, data} -> UInt64:
        var hits = parse_matches(number, data)
        keep(hits)
        return UInt64(len(hits))

    def split() raises {number, data} -> UInt64:
        var fields = parse_split(number, data)
        keep(fields)
        return UInt64(len(fields))

    def replace() raises {number, data} -> UInt64:
        var result = parse_replace(number, data, "#".as_bytes())
        keep(result)
        return UInt64(len(result))

    def transform() raises {number, data} -> UInt64:
        var result = parse_transform(number, data, _count)
        keep(result)
        return UInt64(len(result))

    def sparse_many() raises {number, tail} -> UInt64:
        var r = parse_search(number, tail)
        keep(r)
        return UInt64(r.value().start)

    for sample in range(-2, 7):
        measure(0, n, 1, sample, sparse_one)
        measure(1, n, 1, sample, find)
        measure(2, n, 1, sample, split)
        measure(3, n, 1, sample, replace)
        measure(4, n, 1, sample, transform)
        measure(5, n, 1, sample, sparse_many)


def main() raises:
    header()
    for n in [7, 65, 257, 1027]:
        _run(n)
