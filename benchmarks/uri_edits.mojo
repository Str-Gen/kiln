"""Whole reference normalization, ordered edits and relative resolution."""
from std.benchmark import black_box, keep
from std.testing import assert_equal
from datastructures import normalize_uri, resolve_uri
from uri_inputs import query_text, path_text, address, edit_query, edit_path
from value_timing import header, measure


def _score(text: String) -> UInt64:
    keep(text)
    var data = text.as_bytes()
    return UInt64(len(data)) + UInt64(data[len(data) // 2])


def _normal(n: Int, escapes: Bool) raises:
    var s = address(n, escapes)
    var reference = normalize_uri(s.as_bytes())
    var mode = Int(escapes)
    comptime for w in [1, 8, 16, 32, 64]:
        assert_equal(normalize_uri[w](s.as_bytes()), reference)

        def run() raises {s} -> UInt64:
            return _score(normalize_uri[w](black_box(s.as_bytes())))

        for sample in range(-2, 7):
            measure(mode, n, w, sample, run)


def _edits(n: Int) raises:
    var q = query_text(n)
    var p = path_text(n)
    var base = String("http://u@h/") + p
    var child = String("../next/%7e?q#")

    comptime for w in [1, 8, 16, 32, 64]:
        assert_equal(edit_query[w](q), edit_query(q))
        assert_equal(edit_path[w](p), edit_path(p))
        assert_equal(
            resolve_uri[w](base.as_bytes(), child.as_bytes()),
            resolve_uri(base.as_bytes(), child.as_bytes()),
        )

        def query() raises {q} -> UInt64:
            return _score(edit_query[w](black_box(StringSpan(q))))

        def path() raises {p} -> UInt64:
            return _score(edit_path[w](black_box(StringSpan(p))))

        def resolve() raises {base, child} -> UInt64:
            return _score(
                resolve_uri[w](
                    black_box(base.as_bytes()), black_box(child.as_bytes())
                )
            )

        for sample in range(-2, 7):
            measure(2, n, w, sample, query)
            measure(3, n, w, sample, path)
            measure(4, n, w, sample, resolve)


def main() raises:
    header()
    for n in [7, 67, 509]:
        _normal(n, False)
        _normal(n, True)
        _edits(n)
