"""Independent complete-record grammar and chunk-boundary checks."""

from std.testing import TestSuite, assert_equal, assert_true, assert_raises
from std.collections import ImmSpan
from datastructures import (
    JSONLine,
    JSONLineWriter,
    JSONLinesReader,
    parse_ini,
    JSONError,
    JSONSerializer,
    JSONDocument,
    INIError,
    CSVWriter,
    CSVError,
    CSVReader,
    CSVRow,
    CSVField,
    LineEnding,
)


def _literal_csv(
    data: ImmSpan[UInt8, _], mut rows: List[CSVRow]
) raises CSVError:
    # Parse complete fields with lookahead, no physical-line splitting.
    var pos = 0
    var n = len(data)
    while pos < n:
        var start = pos
        var fields = List[CSVField]()
        while True:
            var first = pos
            var value = List[UInt8]()
            if pos < n and data[pos] == 34:
                pos += 1
                while True:
                    if pos == n:
                        raise CSVError.unterminated(pos)
                    if data[pos] != 34:
                        value.append(data[pos])
                        pos += 1
                    elif pos + 1 < n and data[pos + 1] == 34:
                        value.append(34)
                        pos += 2
                    else:
                        pos += 1
                        break
                if (
                    pos < n
                    and data[pos] != 44
                    and data[pos] != 10
                    and data[pos] != 13
                ):
                    raise CSVError.after_quote(pos)
            else:
                while (
                    pos < n
                    and data[pos] != 44
                    and data[pos] != 10
                    and data[pos] != 13
                ):
                    if data[pos] == 34:
                        raise CSVError.bad_quote(pos)
                    value.append(data[pos])
                    pos += 1
            fields.append(CSVField(first, value^))
            if pos == n or data[pos] != 44:
                break
            pos += 1
        var end = LineEnding.eof
        if pos < n:
            if data[pos] == 13:
                end = LineEnding.cr
                if pos + 1 < n and data[pos + 1] == 10:
                    end = LineEnding.crlf
                    pos += 1
            else:
                end = LineEnding.lf
            pos += 1
        rows.append(CSVRow(start, fields^, end))


def _assert_csv(data: ImmSpan[UInt8, _]) raises:
    var expected = List[CSVRow]()
    var failure = Optional[CSVError]()
    try:
        _literal_csv(data, expected)
    except err:
        failure = err
    for cut in range(len(data) + 1):
        var reader = CSVReader()
        var got = List[CSVRow]()

        def collect(row: CSVRow) {mut got}:
            got.append(row.copy())

        var failed = False
        try:
            reader.feed(data[:cut], collect)
            reader.feed(data[:0], collect)
            reader.feed(data[cut:], collect)
            reader.finish(collect)
        except err:
            failed = True
            assert_true(Bool(failure))
            assert_equal(err, failure.value())
        assert_equal(failed, Bool(failure))
        assert_equal(len(got), len(expected))
        for i in range(len(got)):
            assert_equal(got[i].start, expected[i].start)
            assert_equal(got[i].ending, expected[i].ending)
            assert_equal(len(got[i].fields), len(expected[i].fields))
            for j in range(len(got[i].fields)):
                assert_equal(
                    got[i].fields[j].start, expected[i].fields[j].start
                )
                assert_equal(got[i].fields[j].data, expected[i].fields[j].data)


def test_csv_splits_and_failures() raises:
    var alphabet: List[UInt8] = [97, 34, 44, 13, 10]
    var count = 1
    for n in range(6):
        for word in range(count):
            var data = List[UInt8]()
            var v = word
            for _ in range(n):
                data.append(alphabet[v % 5])
                v //= 5
            _assert_csv(data)
        count *= 5
    for text in [
        String('α,"x\ry\nz\r\n,""q""",b\r\n"last",'),
        String('ok\r\n"bad" x\nignored'),
        String('"x\r\n,ok\n'),
        String("\r\n\r\n,,\n,\r"),
    ]:
        _assert_csv(text.as_bytes())
    var binary: List[UInt8] = [255, 0, 44, 34, 13, 128, 34, 13, 10]
    _assert_csv(binary)


def test_csv_reader_reuse() raises:
    var reader = CSVReader()
    var saved = List[CSVRow]()

    def collect(row: CSVRow) {mut saved}:
        saved.append(row.copy())

    var text = String('ok\n"bad"z\nnext\n')
    with assert_raises(error=CSVError.after_quote(8)):
        reader.feed(text.as_bytes(), collect)
    with assert_raises(error=CSVError.closed()):
        reader.finish(collect)
    assert_equal(len(saved), 1)
    reader.reset()
    text = String("one,,three,")
    var expected = text.split(",")
    for i in range(text.byte_length()):
        reader.feed(text.as_bytes()[i : i + 1], collect)
    reader.finish(collect)
    with assert_raises(error=CSVError.closed()):
        reader.feed(text.as_bytes(), collect)
    assert_equal(len(saved), 2)
    assert_equal(len(saved[1].fields), len(expected))
    for j in range(len(expected)):
        assert_equal(
            String(from_utf8=saved[1].fields[j].data[:]), String(expected[j])
        )


def _csv_golden(
    fields: ImmSpan[CSVField, _], expected: ImmSpan[UInt8, _]
) raises:
    for size in range(1, len(expected) + 2):
        var writer = CSVWriter(fields)
        var parser = CSVReader()
        var bytes = List[UInt8]()
        var rows = List[CSVRow]()

        def collect(row: CSVRow) {mut rows}:
            rows.append(row.copy())

        var buf = List[UInt8](length=size + 2, fill=37)
        while not writer.done():
            assert_equal(writer.write(buf[:0]), 0)
            var k = writer.write(buf[1 : size + 1])
            assert_equal(k, min(size, len(expected) - len(bytes)))
            assert_equal(buf[0], UInt8(37))
            assert_equal(buf[size + 1], UInt8(37))
            for j in range(1 + k, size + 1):
                assert_equal(buf[j], UInt8(37))
            bytes.extend(buf[1 : k + 1])
            parser.feed(buf[1 : k + 1], collect)
            for j in range(size + 2):
                buf[j] = 37
        parser.finish(collect)
        assert_equal(writer.write(Span(buf)), 0)
        assert_equal(len(rows), 1)
        assert_equal(rows[0].ending, LineEnding.crlf)
        assert_equal(len(rows[0].fields), len(fields))
        for j in range(len(fields)):
            assert_equal(rows[0].fields[j].data, fields[j].data)
        assert_equal(len(bytes), len(expected))
        for j in range(len(expected)):
            assert_equal(bytes[j], expected[j])
        writer.reset()
        assert_equal(writer.write(Span(bytes)), len(expected))
        for j in range(len(expected)):
            assert_equal(bytes[j], expected[j])


def _encode_row(values: List[String], expected: String) raises:
    var fields = List[CSVField]()
    for text in values:
        var bytes = List[UInt8]()
        bytes.extend(text.as_bytes())
        fields.append(CSVField(-1, bytes^))
    _csv_golden(fields, expected.as_bytes())


def test_csv_writer_boundaries() raises:
    _encode_row([""], "\r\n")
    _encode_row(["", "a", "", "b", ""], ",a,,b,\r\n")
    _encode_row(
        [" a ", "a,b", '"', "a\nb", "c\rd", "e\r\nf"],
        ' a ,"a,b","""","a\nb","c\rd","e\r\nf"\r\n',
    )
    _encode_row(['""😀é', "0", ""], '"""""😀é",0,\r\n')
    var fields = List[CSVField]()
    with assert_raises(error=CSVError.empty_row()):
        _ = CSVWriter(fields[:])
    fields.append(CSVField(0, [0, 255, 34, 13]))
    var raw: List[UInt8] = [34, 0, 255, 34, 34, 13, 34, 13, 10]
    _csv_golden(fields, raw)


def test_csv_writer_minimal() raises:
    for c in range(256):
        var fields: List[CSVField] = [CSVField(0, [UInt8(c)])]
        var raw = List[UInt8]()
        var quoted = c == 44 or c == 34 or c == 10 or c == 13
        if quoted:
            raw.append(34)
        raw.append(UInt8(c))
        if c == 34:
            raw.append(34)
        if quoted:
            raw.append(34)
        raw.extend([13, 10])
        _csv_golden(fields, raw)


def test_ini_nested_model() raises:
    for count in range(17):
        var source = String("\t; intro\r\n # note\n global\t= 1 = 2 \t\r")
        var expected = Dict[String, Dict[String, String]]()
        var root = Dict[String, String]()
        root["global"] = "1 = 2"
        expected[""] = root^
        for s in range(count):
            var name = String("section-") + String(s)
            source.write(" [  ", name, " ] \t\r\n")
            var group = Dict[String, String]()
            for i in range(s % 7):
                var key = String("key-") + String(i)
                var value = String("β #;=") + String(17 * s + i)
                group[key.copy()] = value.copy()
                source.write("\t", key, "\t =\t", value, "\t\n")
            expected[name.copy()] = group^
        var actual = parse_ini(
            source, max_bytes=source.byte_length(), max_sections=count
        )
        source = String("discard")
        assert_equal(source, "discard")
        assert_equal(len(actual), len(expected))
        for name in expected:
            assert_true(name in actual)
            assert_equal(len(actual[name]), len(expected[name]))
            for key in expected[name]:
                assert_equal(actual[name][key], expected[name][key])
    var parsed = parse_ini(
        "x=\r[区]\rA=\t# literal ; yes\ra=value=more\r[empty]"
    )
    assert_equal(parsed[""]["x"], "")
    assert_equal(parsed["区"]["A"], "# literal ; yes")
    assert_equal(parsed["区"]["a"], "value=more")
    assert_equal(len(parsed["empty"]), 0)
    var empty = parse_ini(
        "", max_bytes=0, max_line=0, max_entries=0, max_sections=0
    )
    assert_equal(len(empty), 1)
    assert_equal(len(empty[""]), 0)


def test_ini_limits_and_diagnostics() raises:
    with assert_raises(error=INIError.invalid_limit()):
        _ = parse_ini("", max_bytes=-1)
    with assert_raises(error=INIError.too_large()):
        _ = parse_ini("é=", max_bytes=2)
    with assert_raises(error=INIError.line_limit(2)):
        _ = parse_ini(";\r\nx=ab", max_line=3)
    with assert_raises(error=INIError.entry_limit(4)):
        _ = parse_ini("a=x\n#\r[b]\nc=y", max_entries=1)
    with assert_raises(error=INIError.section_limit(2)):
        _ = parse_ini("[a]\n[b]", max_sections=1)
    with assert_raises(error=INIError.duplicate_key(3)):
        _ = parse_ini("[a]\n a = 1\r\n a=2")
    with assert_raises(error=INIError.duplicate_section(3)):
        _ = parse_ini("[a]\n#\n[ a ]")
    with assert_raises(error=INIError.duplicate_section(2)):
        _ = parse_ini("a=1\n[a]\nkey=v")
    for bad in [
        String("[]"),
        String("[ ]"),
        String("[a] extra"),
        String("[a"),
        String("[a[b]"),
        String("b"),
        String("=x"),
        String(" \t =  "),
    ]:
        with assert_raises(error=INIError.syntax(2)):
            _ = parse_ini(String("; ok\n") + bad)


def _json_text(doc: JSONDocument) raises -> String:
    var writer = JSONSerializer(doc)
    var bytes = List[UInt8]()
    var page = List[UInt8](length=13, fill=0)
    while not writer.done():
        var size = writer.write(Span(page))
        bytes.extend(page[:size])
    return String(from_utf8=bytes[:])


def _check_json_lines(data: ImmSpan[UInt8, _]) raises:
    for cut in range(len(data) + 1):
        var got = List[JSONLine]()

        def collect(row: JSONLine) {mut got}:
            got.append(row.copy())

        var reader = JSONLinesReader(max_depth=2)
        reader.feed(data[:cut], collect)
        reader.feed(data[:0], collect)
        reader.feed(data[cut:], collect)
        reader.finish(collect)
        var at = 0
        var number = 0
        while at < len(data):
            var j = at
            while j < len(data) and data[j] != 10:
                j += 1
            var stop = j
            if j < len(data) and j > at and data[j - 1] == 13:
                stop -= 1
            assert_true(number < len(got))
            ref row = got[number]
            assert_equal(row.start, at)
            assert_equal(row.number, number + 1)
            assert_equal(row.terminated, j < len(data))
            var expected = Optional[JSONDocument]()
            try:
                expected = JSONDocument(data[at:stop], max_depth=2)
            except err:
                assert_true(Bool(row.failure))
                assert_equal(row.failure.value(), err)
            assert_equal(Bool(row.document), Bool(expected))
            if expected:
                assert_true(not row.failure)
                assert_equal(
                    _json_text(row.document.value()),
                    _json_text(expected.value()),
                )
            at = j + 1
            number += 1
        assert_equal(len(got), number)


def test_json_lines_recovery() raises:
    _check_json_lines(StringSpan("").as_bytes())
    _check_json_lines(
        StringSpan("true\r\n{bad\n\n[1,\r2]\n{} {}\nnull").as_bytes()
    )
    _check_json_lines(
        StringSpan('\n"😀\\n"\r\n[[[]]]\n{"a":0,"a":1}\nfalse\n').as_bytes()
    )
    _check_json_lines(StringSpan("1\r2\r\n \r \n[\n]\ntrue\r").as_bytes())
    var bad: List[UInt8] = [239, 187, 191, 48, 10, 34, 255, 34, 10, 49, 10, 50]
    _check_json_lines(bad)
    with assert_raises(error=JSONError.invalid_depth()):
        _ = JSONLinesReader(max_depth=-1)
    var reader = JSONLinesReader()
    var hits = 0

    def count(row: JSONLine) {mut hits}:
        hits += Int(Bool(row.document))

    reader.finish(count)
    with assert_raises(error=JSONError.closed()):
        reader.finish(count)
    reader.reset()
    reader.feed(StringSpan("1\n2").as_bytes(), count)
    reader.finish(count)
    assert_equal(hits, 2)


def test_json_line_sinks() raises:
    var source = String(' { "x" : [true, "😀\\r\\n", -1.50e2] } ')
    var doc = JSONDocument(source.as_bytes())
    var expected = String('{"x":[true,"😀\\r\\n",-1.50e2]}\n')
    for size in range(1, expected.byte_length() + 2):
        var writer = JSONLineWriter(doc)
        var buf = List[UInt8](length=size + 2, fill=255)
        var bytes = List[UInt8]()
        while not writer.done():
            assert_equal(writer.write(buf[:0]), 0)
            var k = writer.write(buf[1 : size + 1])
            assert_equal(k, min(size, expected.byte_length() - len(bytes)))
            assert_equal(buf[0], UInt8(255))
            for i in range(k + 1, len(buf)):
                assert_equal(buf[i], UInt8(255))
            bytes.extend(buf[1 : k + 1])
            for i in range(len(buf)):
                buf[i] = 255
        assert_equal(writer.write(Span(buf)), 0)
        assert_equal(String(from_utf8=bytes[:]), expected)
        writer.reset()
        assert_equal(writer.write(Span(bytes)), len(bytes))
        assert_equal(String(from_utf8=bytes[:]), expected)
        _check_json_lines(bytes)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
