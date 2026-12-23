"""Run record-format checks before measuring steady-state work."""

from std.testing import assert_equal, assert_true
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import (
    JSONLine,
    JSONLineWriter,
    JSONLinesReader,
    parse_ini,
    CSVWriter,
    CSVField,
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


def _emit_csv[
    chunk: Int
](fields: ImmSpan[CSVField, _], mut bytes: List[UInt8]) raises -> Int:
    var writer = CSVWriter(fields)
    var k = 0
    while not writer.done():
        var stop = len(bytes) if chunk == 0 else min(k + chunk, len(bytes))
        var size = writer.write(bytes[k:stop])
        if not size:
            raise "CSV destination too short"
        k += size
    keep(bytes)
    return k


def _csv_output(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[List[CSVField]]()
    var bytes = List[UInt8](length=2 * n + 6, fill=0)
    for v in range(2):
        var fields = List[CSVField]()
        fields.append(CSVField(0, []))
        var body = List[UInt8]()
        var expected = List[UInt8]()
        expected.append(44)
        if mode:
            expected.append(34)
        for i in range(n):
            var c = UInt8(65 + v)
            if mode == 1 and i == n - 1:
                c = UInt8(44 if v == 0 else 13)
            if mode == 2 and i % 2 == 0:
                c = 34
            body.append(c)
            expected.append(c)
            if c == 34:
                expected.append(34)
        if mode:
            expected.append(34)
        expected.extend([44, 13, 10])
        fields.append(CSVField(1, body^))
        fields.append(CSVField(2, []))
        comptime for chunk in [0, 5]:
            assert_equal(_emit_csv[chunk](fields, bytes), len(expected))
            for j in range(len(expected)):
                assert_equal(bytes[j], expected[j])
        inputs.append(fields^)
    var turns = max(2, min(4096, 65536 // n))
    comptime for chunk in [0, 5]:
        comptime name = "scalar" if chunk == 0 else "chunk"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                var size = _emit_csv[chunk](black_box(inputs[j % 2][:]), bytes)
                check += size + Int(bytes[size // 2])
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def _ini_text(n: Int, mode: Int, v: Int) -> String:
    var s = String("; header\r\n")
    for i in range(n):
        if mode and i % 8 == 0:
            s.write(" [ s", i // 8, " ]\n")
        s.write("\tk", i, " = v", i + v, "=x \r\n")
    return s^


def _ini(n: Int, mode: Int, label: StringSpan) raises:
    var inputs = List[String]()
    for v in range(2):
        var source = _ini_text(n, mode, v)
        var tree = parse_ini(source)
        assert_equal(len(tree), 1 + ((n + 7) // 8 if mode else 0))
        for i in range(n):
            var name = String("s") + String(i // 8) if mode else String()
            var key = String("k") + String(i)
            var value = String("v") + String(i + v) + String("=x")
            assert_equal(tree[name][key], value)
        inputs.append(source^)
    var turns = max(2, min(512, 2048 // n))
    for sample in range(-2, 7):
        var check = 0
        var start = perf_counter_ns()
        for j in range(turns):
            var result = parse_ini(black_box(StringSpan(inputs[j % 2])))
            keep(result)
            check += len(result) - 1 + len(result[""])
        report(
            label, n, "scalar", sample, turns, perf_counter_ns() - start, check
        )


def _json_batch[chunk: Int](data: ImmSpan[UInt8, _]) raises -> Int:
    var parser = JSONLinesReader()
    var page = List[UInt8](length=32 if chunk == 0 else 3, fill=0)
    var score = 0

    def consume(row: JSONLine) {mut page, mut score}:
        score += row.start + row.number
        if row.document:
            var writer = JSONLineWriter(row.document.value())
            while not writer.done():
                var n = writer.write(Span(page))
                keep(page)
                score += n
                if writer.done():
                    score += Int(page[n - 1])
        else:
            score -= 1

    comptime if chunk == 0:
        parser.feed(data, consume)
    else:
        for i in range(0, len(data), chunk):
            parser.feed(data[i : min(i + chunk, len(data))], consume)
    parser.finish(consume)
    return score


def _json_records(n: Int, mixed: Bool, label: StringSpan) raises:
    var inputs = List[String]()
    for v in range(2):
        var text = String()
        var expected = 0
        for i in range(n):
            var bad = mixed and i % 4 == v
            expected += text.byte_length() + i + 1
            if bad:
                text.write("[,]")
                expected -= 1
            else:
                var row = String('{"i":') + String(i + v) + String("}")
                text.write(row)
                expected += row.byte_length() + 1 + 10
            if i + 1 < n:
                text.write("\r\n" if v else "\n")
        assert_equal(_json_batch[0](text.as_bytes()), expected)
        assert_equal(_json_batch[11](text.as_bytes()), expected)
        inputs.append(text^)
    var turns = max(2, min(1024, 2048 // n))
    comptime for chunk in [0, 11]:
        comptime name = "scalar" if chunk == 0 else "chunk"
        for sample in range(-2, 7):
            var check = 0
            var start = perf_counter_ns()
            for j in range(turns):
                check += _json_batch[chunk](black_box(inputs[j % 2].as_bytes()))
            report(
                label, n, name, sample, turns, perf_counter_ns() - start, check
            )


def main() raises:
    header()
    for n in [1, 17, 257, 4097]:
        _csv_inputs(n, 0, "csv-simple")
        _csv_inputs(n, 1, "csv-quoted")
        _csv_inputs(n, 2, "csv-empty")

    for n in [1, 17, 257, 4097, 65539]:
        _csv_output(n, 0, "output-simple")
        _csv_output(n, 1, "output-last")
        _csv_output(n, 2, "output-quotes")

    for n in [1, 17, 257, 1025]:
        _ini(n, 0, "ini-flat")
        _ini(n, 1, "ini-sections")

    for n in [1, 17, 257, 1025]:
        _json_records(n, False, "jsonl-valid")
        _json_records(n, True, "jsonl-mixed")
