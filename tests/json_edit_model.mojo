"""Check edited snapshots against separately parsed expected JSON."""
from std.testing import assert_equal, assert_raises
from datastructures import (
    JSONDocument,
    JSONKind,
    JSONSerializer,
    JSONDuplicates,
    JSONAccessError,
)


def document(s: StringSpan) raises -> JSONDocument:
    return JSONDocument(s.as_bytes(), 16384, duplicates=JSONDuplicates.preserve)


def render(doc: JSONDocument) raises -> String:
    var writer = JSONSerializer(doc)
    var scratch = List[UInt8](length=17, fill=0)
    var out = List[UInt8]()
    while not writer.done():
        var n = writer.write(scratch)
        out.extend(Span(scratch)[:n])
    return String(from_utf8=Span(out))


def check(doc: JSONDocument, expected: StringSpan) raises:
    var want = document(expected)
    assert_equal(render(doc), render(want))
    assert_equal(len(doc), len(want))
    for node in range(len(doc)):
        var kind = want.kind(node)
        assert_equal(doc.kind(node), kind)
        if kind == JSONKind.string or kind == JSONKind.number:
            assert_equal(doc.text(node), want.text(node))
        assert_equal(doc.child_count(node), want.child_count(node))
        for i in range(want.child_count(node)):
            var c = want.child(node, i)
            assert_equal(doc.child(node, i), c)
            if kind == JSONKind.object:
                var key = want.key(node, i)
                assert_equal(doc.key(node, i), key)
                try:
                    _ = want.member(node, key)
                except e:
                    assert_equal(e, JSONAccessError.ambiguous_key)
                    with assert_raises(error=JSONAccessError.ambiguous_key):
                        _ = doc.member(node, key)
                    continue
                assert_equal(doc.member(node, key), c)
