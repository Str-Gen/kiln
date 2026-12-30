"""Compare quoted labels at every offset, control, marker and vector tail."""
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import write_graphviz_label, write_quoted_path


def _model(text: StringSpan) raises -> String:
    var bytes = List[UInt8]()
    bytes.append(34)
    for c in text.as_bytes():
        if c == 10:
            bytes.append(92)
            bytes.append(110)
        else:
            if c == 34 or c == 92:
                bytes.append(92)
            bytes.append(c)
    bytes.append(34)
    return String(from_utf8=Span(bytes))


def _tails[width: Int]() raises:
    var markers = String()
    for i in range(251):
        if i % 17 == 3:
            markers.write('"')
        elif i % 9 == 1:
            markers.write("\\")
        elif i % 13 == 0:
            markers.write("\n")
        else:
            markers.write("x")
    var data = StringSpan(markers)
    for offset in range(65):
        for size in range(131):
            var text = data[byte = offset : offset + size]
            var out = String()
            write_graphviz_label[width](out, text)
            assert_equal(out, _model(text))
    for n in range(131):
        var text = String("é🙂東京", data[byte=0:n], 'µ\n\\"')
        var out = String()
        write_graphviz_label[width](out, text)
        assert_equal(out, _model(text))


def test_unaligned_and_unicode() raises:
    comptime for p in range(7):
        _tails[1 << p]()


def test_literals_and_path_overlap() raises:
    var out = String("#")
    write_graphviz_label(out, "")
    write_graphviz_label(out, "node")
    write_graphviz_label(out, "<b>text</b>")
    write_graphviz_label(out, "\\N\n")
    assert_equal(out, '#"""node""<b>text</b>""\\\\N\\n"')
    for s in ["plain", "", 'quote"', "a\\", "\t", 'a\\"b', "é→☃"]:
        var actual = String()
        var path = String()
        write_graphviz_label(actual, s)
        write_quoted_path(path, s)
        assert_equal(actual, path)
        assert_equal(actual, _model(s))


def _controls[width: Int]() raises:
    for c in range(128):
        var bytes = List[UInt8](length=135, fill=65)
        bytes[c] = UInt8(c)
        var s = String(from_utf8=Span(bytes))
        var out = String("prefix")
        if (c < 32 and c != 10 and c != 9) or c == 127:
            with assert_raises(contains="control"):
                write_graphviz_label[width](out, s)
            assert_equal(out, "prefix")
        else:
            write_graphviz_label[width](out, s)
            assert_equal(out, String("prefix", _model(s)))
    var late = String('ça\n\\"')
    for _ in range(134):
        var s = String(late, "\0")
        var out = String()
        with assert_raises(contains="control"):
            write_graphviz_label[width](out, s)
        assert_equal(out, "")
        late.write("z")


def test_every_ascii_byte() raises:
    comptime for p in range(7):
        _controls[1 << p]()


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
