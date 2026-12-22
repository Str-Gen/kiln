"""Run record-format checks before measuring steady-state work."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    CSVReader,
    CSVRow,
    LineEnding,
)
from timing import header, report


def _csv_fixture(mode: Int, v: Int) -> String:
    if mode == 0:
        return String("a,,c\r\n" if v == 0 else "b,,c\r\n")
    if mode == 1:
        return String(
            '"a,b","x""y","u\r\nv"\r\n' if v
            == 0 else '"a,c","x""y","u\r\nv"\r\n'
        )
    return String(",,,,,,\r\n" if v == 0 else ",,,,,,,\r\n")


def _expected(mode: Int, v: Int) -> List[String]:
    if mode == 0:
        return [String("a" if v == 0 else "b"), String(), String("c")]
    if mode == 1:
        return [
            String("a,b" if v == 0 else "a,c"),
            String('x"y'),
            String("u\r\nv"),
        ]
    return List[String](length=7 + v, fill=String())


def _read_csv[chunk: Int](data: ImmSpan[UInt8, _]) raises -> Int:
    var score = 0
    var parser = CSVReader()

    def consume(row: CSVRow) {mut score}:
        keep(row.fields)
        score += row.start + len(row.fields)
        for field in row.fields:
            score += field.start + len(field.data)
            if field.data:
                score += Int(field.data[0])

    comptime if chunk == 0:
        parser.feed(data, consume)
    else:
        for i in range(0, len(data), chunk):
            parser.feed(data[i : min(i + chunk, len(data))], consume)
    parser.finish(consume)
    return score


def _csv_inputs(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[String]()
    for v in range(2):
        var one = _csv_fixture(mode, v)
        var expected = _expected(mode, v)
        var text = String()
        for _ in range(n):
            text.write(one)
        var parser = CSVReader()
        var hits = 0
        var valid = True

        def verify(row: CSVRow) {expected, mut hits, mut valid, one}:
            valid = (
                valid
                and row.start == hits * one.byte_length()
                and row.ending == LineEnding.crlf
                and len(row.fields) == len(expected)
            )
            for i in range(min(len(row.fields), len(expected))):
                var bytes = expected[i].as_bytes()
                ref actual = row.fields[i].data
                valid = valid and len(bytes) == len(actual)
                for j in range(min(len(bytes), len(actual))):
                    valid = valid and bytes[j] == actual[j]
            hits += 1

        parser.feed(text.as_bytes(), verify)
        parser.finish(verify)
        assert_equal(hits, n)
        assert_true(valid)
        assert_equal(
            _read_csv[0](text.as_bytes()), _read_csv[7](text.as_bytes())
        )
        inputs.append(text^)
    var turns = max(2, min(4096, 8192 // n))
    comptime for chunk in [0, 7]:
        comptime name = "scalar" if chunk == 0 else "chunk"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                check += _read_csv[chunk](black_box(inputs[j % 2].as_bytes()))
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def main() raises:
    header()
    for n in [1, 17, 257, 4097]:
        _csv_inputs(n, 0, "csv-simple")
        _csv_inputs(n, 1, "csv-quoted")
        _csv_inputs(n, 2, "csv-empty")
