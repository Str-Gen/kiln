"""Check token counts and rejection offsets before measuring JSON operations."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.time import perf_counter_ns
from std.testing import assert_equal, assert_raises
from datastructures import JSONValidator, JSONError, json_tokens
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


def main() raises:
    header()
    for n in [1, 16, 128, 1024]:
        comptime for chunked in [False, True]:
            _validate[chunked](n, 0, "objects")
            _validate[chunked](n, 1, "escapes")
            _validate[chunked](n, 2, "depth")
            _validate[chunked](n, 3, "malformed")
