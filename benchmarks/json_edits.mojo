"""Compare complete owned documents, separating parsing, copying and edits."""
from std.benchmark import keep
from datastructures import (
    JSONDocument,
    json_pointer,
    json_replace,
    json_insert_member,
    json_insert_element,
    json_erase,
)
from value_timing import header, measure


def _case(n: Int) raises:
    var rows = List[String](capacity=n)
    for i in range(n):
        rows.append(String('{"x":') + String(i) + "}")
    var text = (
        String('{"rows":[') + StringSpan(",").join(rows) + '],"tail":true}'
    )
    var item = JSONDocument(StringSpan('{"x":-1}').as_bytes())
    var doc = JSONDocument(text.as_bytes())
    var target = String("/rows/") + String(n // 2)
    var member = target + "/y"
    var field = target + "/x"
    var reps = max(2, 512 // n)
    comptime for mode in range(6):

        def run() raises {doc, text, target, member, field, item} -> UInt64:
            var x: JSONDocument
            comptime if mode == 0:
                x = JSONDocument(text.as_bytes())
            elif mode == 1:
                x = doc.copy()
            elif mode == 2:
                x = json_replace(doc, field, item)
            elif mode == 3:
                x = json_insert_member(doc, member, item)
            elif mode == 4:
                x = json_insert_element(doc, target, item)
            else:
                x = json_erase(doc, target)
            keep(x)
            var h = UInt64(x.child_count(json_pointer(x, "/rows")))
            comptime if mode != 5:
                h = h * 257 + UInt64(x.child_count(json_pointer(x, target)))
                h = h * 257 + UInt64(x.child_count(json_pointer(x, field)))
            return h

        for sample in range(-2, 7):
            measure(mode, n, 1, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [1, 17, 257, 4099]:
        _case(n)
