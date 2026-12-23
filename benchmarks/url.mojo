"""Check full URI components before timing byte and delimiter workloads."""

from std.benchmark import black_box, keep
from std.collections import ImmSpan
from std.testing import assert_equal, assert_raises
from std.time import perf_counter_ns
from datastructures import (
    URIView,
    URLError,
    PathSegments,
    QueryPairs,
    percent_encode,
    percent_decode,
)
from timing import header, report


def _input(n: Int, mode: Int) -> List[UInt8]:
    var state = UInt64(20261222)
    var plain = StringSpan("AZby.._-90~").as_bytes()
    var mixed = StringSpan("a+b/c:~?name=2 &x=%25").as_bytes()
    var data = List[UInt8](capacity=n)
    for _ in range(n):
        state = state * 6364136223846793005 + 1442695040888963407
        var sample = Int(state >> 56)
        if mode == 0:
            data.append(plain[sample % len(plain)])
        elif mode == 1:
            data.append(mixed[sample % len(mixed)])
        else:
            data.append(UInt8(sample))
    return data^


def _verify(raw: ImmSpan[UInt8, _], encoded: ImmSpan[UInt8, _]) raises:
    var j = 0
    for c in raw:
        var safe = (
            (48 <= c and c <= 57)
            or (65 <= c and c <= 90)
            or (97 <= c and c <= 122)
            or c == 45
            or c == 46
            or c == 95
            or c == 126
        )
        if safe:
            assert_equal(encoded[j], c)
            j += 1
        else:
            assert_equal(encoded[j], 37)
            var pair = String(from_utf8=encoded[j + 1 : j + 3])
            assert_equal(atol(pair, 16), Int(c))
            assert_equal(pair.upper(), pair)
            j += 3
    assert_equal(j, len(encoded))
    var decoded = percent_decode(encoded)
    assert_equal(Span(decoded) == raw, True)


def _percent[encode: Bool](n: Int, mode: Int, label: StringSpan) raises:
    var raw = _input(n, mode)
    var encoded = percent_encode(raw)
    _verify(raw, encoded)
    var iterations = max(2, min(4096, 65536 // max(1, n)))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            var result: List[UInt8]
            comptime if encode:
                result = percent_encode(black_box(Span(raw)))
            else:
                result = percent_decode(black_box(Span(encoded)))
            keep(Span(result))
            checksum += len(result)
            if result:
                checksum += Int(result[len(result) // 2])
        var elapsed = perf_counter_ns() - start
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _query(n: Int, escaped: Bool) -> String:
    if escaped:
        return String("a%26b=x%3Dy+&%00=%ff&") * n
    return String("a=1&b&c=&d=3=4&") * n


def _query_work[walk: Bool](n: Int, escaped: Bool, label: StringSpan) raises:
    var raw = _query(n, escaped)
    var data = raw.as_bytes()
    var pairs = QueryPairs(data)
    var model = raw.split("&")
    assert_equal(len(pairs), len(model) if n else 0)
    var index = 0
    var expected = 0
    for pair in pairs:
        var parts = model[index].split("=", 1)
        assert_equal(pair.key == parts[0].as_bytes(), True)
        assert_equal(pair.has_value, len(parts) == 2)
        if pair.has_value:
            assert_equal(pair.value == parts[1].as_bytes(), True)
        else:
            assert_equal(len(pair.value), 0)
        expected += model[index].byte_length()
        index += 1
    assert_equal(index, len(pairs))
    var iterations = max(2, min(4096, 65536 // max(1, len(data))))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            comptime if walk:
                var cursor = black_box(pairs)
                for pair in cursor:
                    checksum += (
                        len(pair.key) + len(pair.value) + Int(pair.has_value)
                    )
            else:
                var checked = QueryPairs(black_box(data))
                keep(checked)
                checksum += len(checked)
        var elapsed = perf_counter_ns() - start
        assert_equal(checksum, iterations * (expected if walk else index))
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _path(n: Int, escaped: Bool) -> String:
    if escaped:
        return String("/%2F/%ff/ab%3Fx") * n
    return String("/alpha//b+c/") * n


def _path_work[walk: Bool](n: Int, escaped: Bool, label: StringSpan) raises:
    var raw = _path(n, escaped)
    var data = raw.as_bytes()
    var path = PathSegments(data)
    var model = raw.split("/")
    assert_equal(len(path), len(model) - 1)
    var index = 0
    var expected = 0
    for part in path:
        index += 1
        assert_equal(part.encoded == model[index].as_bytes(), True)
        expected += model[index].byte_length()
    assert_equal(index, len(path))
    var iterations = max(2, min(4096, 65536 // max(1, len(data))))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            comptime if walk:
                var cursor = black_box(path)
                for part in cursor:
                    checksum += len(part.encoded)
            else:
                var checked = PathSegments(black_box(data))
                keep(checked)
                checksum += len(checked)
        var elapsed = perf_counter_ns() - start
        assert_equal(checksum, iterations * (expected if walk else index))
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def _uri(n: Int, mode: Int) -> String:
    if mode == 0:
        return String("https://host.example") + _path(n, False) + "#"
    var source = (
        String("X+v.1://u:p@[::ffff:192.0.2.128]:8080")
        + _path(n, True)
        + "?"
        + _query(n, True)
        + "#part"
    )
    if mode == 2:
        source.write("%2")
    return source^


def _uri_work(n: Int, mode: Int, label: StringSpan) raises:
    var input = _uri(n, mode)
    var data = input.as_bytes()
    var expected = -1
    if mode == 2:
        with assert_raises(error=URLError.incomplete_escape(len(data) - 2)):
            _ = URIView(data)
    else:
        var view = URIView(data)
        assert_equal(view.fragment.present(), True)
        assert_equal(view.query.present(), mode == 1)
        assert_equal(view.port.present(), mode == 1)
        assert_equal(view.userinfo.present(), mode == 1)
        var path = _path(n, mode == 1)
        assert_equal(view.path.encoded == path.as_bytes(), True)
        if mode == 0:
            assert_equal(
                view.scheme.encoded == StringSpan("https").as_bytes(), True
            )
            assert_equal(
                view.host.encoded == StringSpan("host.example").as_bytes(), True
            )
            assert_equal(len(view.fragment.encoded), 0)
            assert_equal(view.authority.encoded == view.host.encoded, True)
        else:
            assert_equal(
                view.scheme.encoded == StringSpan("X+v.1").as_bytes(), True
            )
            assert_equal(
                view.host.encoded
                == StringSpan("[::ffff:192.0.2.128]").as_bytes(),
                True,
            )
            assert_equal(
                view.authority.encoded
                == StringSpan("u:p@[::ffff:192.0.2.128]:8080").as_bytes(),
                True,
            )
            assert_equal(
                view.userinfo.encoded == StringSpan("u:p").as_bytes(), True
            )
            assert_equal(
                view.port.encoded == StringSpan("8080").as_bytes(), True
            )
            assert_equal(
                view.fragment.encoded == StringSpan("part").as_bytes(), True
            )
            var query = _query(n, True)
            assert_equal(view.query.encoded == query.as_bytes(), True)
        expected = (
            len(view.path.encoded)
            + len(view.host.encoded)
            + len(view.query.encoded)
        )
    var iterations = max(2, min(4096, 65536 // len(data)))
    for sample in range(-2, 7):
        var checksum = 0
        var start = perf_counter_ns()
        for _ in range(iterations):
            try:
                var uri = URIView(black_box(data))
                keep(uri)
                checksum += (
                    len(uri.path.encoded)
                    + len(uri.host.encoded)
                    + len(uri.query.encoded)
                )
            except:
                checksum -= 1
        var elapsed = perf_counter_ns() - start
        assert_equal(checksum, iterations * expected)
        report(label, n, "scalar", sample, iterations, elapsed, checksum)


def main() raises:
    header()
    for n in [0, 1, 15, 32, 257, 4099, 65537]:
        _percent[True](n, 0, "encode-plain")
        _percent[False](n, 0, "decode-plain")
        _percent[True](n, 1, "encode-mixed")
        _percent[False](n, 1, "decode-mixed")
        _percent[True](n, 2, "encode-binary")
        _percent[False](n, 2, "decode-binary")
    for n in [0, 1, 16, 128, 4096]:
        _query_work[False](n, False, "query-check")
        _query_work[True](n, False, "query-walk")
        _query_work[False](n, True, "query-escaped-check")
        _query_work[True](n, True, "query-escaped-walk")
        _path_work[False](n, False, "path-check")
        _path_work[True](n, False, "path-walk")
        _path_work[False](n, True, "path-escaped-check")
        _path_work[True](n, True, "path-escaped-walk")
        _uri_work(n, 0, "uri-path")
        _uri_work(n, 1, "uri-ipv6")
        _uri_work(n, 2, "uri-reject")
