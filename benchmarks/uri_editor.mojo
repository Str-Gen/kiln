"""Time complete URI parsing and independent component edits."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import URIEditor
from value_timing import header, measure


def _case[w: Int](body: String, pattern: Int) raises:
    var n = body.byte_length()
    var total = String("https://h/") + body + "?" + body
    var path_editor = URIEditor[w]("https://h/a".as_bytes())
    var query_editor = URIEditor[w]("https://h?a".as_bytes())
    var data = body.as_bytes()

    def parse() raises {total} -> UInt64:
        var uri = URIEditor[w](total.as_bytes())
        keep(uri)
        return UInt64(len(uri))

    def path() raises {mut path_editor, data} -> UInt64:
        path_editor.set_encoded_path(data)
        keep(path_editor)
        return UInt64(len(path_editor))

    def query() raises {mut query_editor, data} -> UInt64:
        query_editor.set_encoded_query(data)
        keep(query_editor)
        return UInt64(len(query_editor))

    def build() raises {data} -> UInt64:
        var uri = URIEditor[w]()
        uri.set_scheme("https".as_bytes())
        uri.set_encoded_authority("h".as_bytes())
        uri.set_encoded_path(data)
        uri.set_encoded_query(data)
        var s = uri.encoded()
        keep(s)
        var bytes = s.as_bytes()
        return (
            UInt64(len(bytes))
            + UInt64(bytes[0])
            + UInt64(bytes[len(bytes) // 2])
            + UInt64(bytes[len(bytes) - 1])
        )

    assert_equal(URIEditor[w](total.as_bytes()).encoded(), total)
    _ = path()
    _ = query()
    assert_equal(path_editor.encoded(), String("https://h/") + body)
    assert_equal(query_editor.encoded(), String("https://h?") + body)
    var mode = pattern * 10
    var reps = max(2, 4096 // n)
    for sample in range(-2, 7):
        measure(mode, n, w, sample, parse, repetitions=reps)
        measure(mode + 1, n, w, sample, path, repetitions=reps)
        measure(mode + 2, n, w, sample, query, repetitions=reps)
        measure(mode + 3, n, w, sample, build, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        for pattern in range(2):
            var data = List[UInt8](length=n, fill=97)
            if pattern:
                for i in range(0, n - 2, 61):
                    data[i] = 37
                    data[i + 1] = 50
                    data[i + 2] = 102
            var body = String(unsafe_from_utf8=data)
            comptime for w in [1, 4, 8, 16, 32, 64]:
                _case[w](body, pattern)
