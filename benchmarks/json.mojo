"""Check token counts and rejection offsets before measuring JSON operations."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from std.testing import assert_equal, assert_raises
from datastructures import (
    JSONSerializer,
    JSONDocument,
    JSONNumbers,
    JSONKind,
    JSONValidator,
    JSONError,
    json_tokens,
)
from timing import header, report


def _document(n: Int, mode: Int) -> String:
    if mode == 2:
        return String("[") * n + "true" + String("]") * n
    var object = String('{"id":12345,"ok":true,"a":"abc\\u2603"}')
    var escaped = String('"x\\n\\"\\uD83D\\uDE00é"')
    var text = String("[")
    for j in range(n):
        if j:
            text.write(",")
        if mode == 1:
            text.write(escaped)
        else:
            text.write(object)
    if mode == 3:
        text.write("}")
    else:
        text.write("]")
    return text^


def _run[
    chunked: Bool
](mut parser: JSONValidator, data: ImmSpan[UInt8, _]) -> Int:
    parser.reset()
    try:
        comptime if chunked:
            for i in range(0, len(data), 31):
                parser.feed(data[i : min(i + 31, len(data))])
        else:
            parser.feed(data)
        parser.finish()
        return parser.consumed()
    except:
        return -1


def _validate[chunked: Bool](n: Int, mode: Int, label: StringSpan) raises:
    var text = _document(n, mode)
    var data = text.as_bytes()
    var parser = JSONValidator(max_depth=4096)
    if mode == 3:
        with assert_raises(error=JSONError.syntax(len(data) - 1)):
            _ = json_tokens(data, max_depth=4096)
    else:
        var tokens = json_tokens(data, max_depth=4096)
        assert_equal(len(tokens), 14 * n + 1 if mode == 0 else 2 * n + 1)
        assert_equal(tokens[0].start, 0)
        assert_equal(tokens[len(tokens) - 1].end, len(data))
    assert_equal(_run[chunked](parser, data), -1 if mode == 3 else len(data))
    var iterations = max(4, min(4096, 65536 // len(data)))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            checksum += _run[chunked](parser, black_box(data))
        var elapsed = perf_counter_ns() - start
        report(
            label,
            n,
            "chunks" if chunked else "scalar",
            sample,
            iterations,
            elapsed,
            checksum,
        )


def _check_tree(doc: JSONDocument, n: Int, mode: Int) raises:
    if mode == 2:
        assert_equal(len(doc), n + 1)
        for i in range(n):
            assert_equal(doc.kind(i), JSONKind.array)
            assert_equal(doc.child_count(i), 1)
            assert_equal(doc.child(i, 0), i + 1)
        assert_equal(doc.kind(n), JSONKind.true_value)
        return
    assert_equal(len(doc), 1 + n * (4 if mode == 0 else 1))
    assert_equal(doc.kind(0), JSONKind.array)
    assert_equal(doc.child_count(0), n)
    for i in range(n):
        var node = doc.child(0, i)
        if mode == 1:
            assert_equal(doc.kind(node), JSONKind.string)
            assert_equal(doc.text(node), 'x\n"😀é')
        else:
            assert_equal(doc.child_count(node), 3)
            assert_equal(doc.number(doc.member(node, "id")), Float64(12345))
            assert_equal(doc.kind(doc.member(node, "ok")), JSONKind.true_value)
            assert_equal(doc.text(doc.member(node, "a")), "abc☃")


def _tree(n: Int, mode: Int, label: StringSpan) raises:
    var text = _document(n, mode)
    var data = text.as_bytes()
    if mode == 3:
        with assert_raises(error=JSONError.syntax(len(data) - 1)):
            _ = JSONDocument(data, 4096, numbers=JSONNumbers.finite)
    else:
        var doc = JSONDocument(data, 4096, numbers=JSONNumbers.finite)
        _check_tree(doc, n, mode)
    var iterations = max(4, min(4096, 65536 // len(data)))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            try:
                var tree = JSONDocument(
                    black_box(data), 4096, numbers=JSONNumbers.finite
                )
                keep(tree)
                checksum += tree.child_count(0)
            except:
                checksum -= 1
        var elapsed = perf_counter_ns() - start
        assert_equal(
            checksum,
            iterations * (-1 if mode == 3 else (1 if mode == 2 else n)),
        )
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _emit(n: Int, mode: Int, width: Int, label: StringSpan) raises:
    var input = _document(n, mode)
    var doc = JSONDocument(input.as_bytes(), 4096)
    var expected = input.replace("\\u2603", "☃").replace("\\uD83D\\uDE00", "😀")
    var output = List[UInt8](length=width, fill=0)
    var writer = JSONSerializer(doc)
    var all_bytes = List[UInt8]()
    while not writer.done():
        var size = writer.write(output)
        assert_equal(size > 0 and size <= width, True)
        all_bytes.extend(Span(output)[:size])
    assert_equal(Span(all_bytes) == expected.as_bytes(), True)
    var iterations = max(4, min(4096, 65536 // input.byte_length()))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            writer.reset()
            while not writer.done():
                var size = writer.write(output)
                keep(Span(output)[:size])
                checksum += size
        var elapsed = perf_counter_ns() - start
        assert_equal(checksum, iterations * expected.byte_length())
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def main() raises:
    header()
    for n in [1, 16, 128, 1024]:
        comptime for chunked in [False, True]:
            _validate[chunked](n, 0, "objects")
            _validate[chunked](n, 1, "escapes")
            _validate[chunked](n, 2, "depth")
            _validate[chunked](n, 3, "malformed")
        _tree(n, 0, "tree-objects")
        _tree(n, 1, "tree-escapes")
        _tree(n, 2, "tree-depth")
        _tree(n, 3, "tree-malformed")
        _emit(n, 0, 1, "emit-objects-1")
        _emit(n, 0, 31, "emit-objects-31")
        _emit(n, 0, 4096, "emit-objects-4096")
        _emit(n, 1, 1, "emit-escapes-1")
        _emit(n, 1, 31, "emit-escapes-31")
        _emit(n, 1, 4096, "emit-escapes-4096")
        _emit(n, 2, 31, "emit-depth-31")
