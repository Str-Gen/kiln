"""Compare complete owned snapshots and a prepared five-step JSON batch."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import (
    JSONDocument,
    JSONEdit,
    json_add,
    json_apply,
    json_copy,
    json_move,
    json_pointer,
)
from value_timing import header, measure


def _steps(a: JSONDocument, b: JSONDocument) -> List[JSONEdit]:
    var plan = List[JSONEdit](capacity=5)
    plan.append(JSONEdit.add("/rows/-", a.copy()))
    plan.append(JSONEdit.copy_from("/rows/0", "/saved"))
    plan.append(JSONEdit.move_from("/rows/0", "/rows/-"))
    plan.append(JSONEdit.replace("/rows/0", b.copy()))
    plan.append(JSONEdit.remove("/saved"))
    return plan^


def _consume(doc: JSONDocument) raises -> UInt64:
    var rows = json_pointer(doc, "/rows")
    var n = doc.child_count(rows)
    var head = doc.text(json_pointer(doc, "/head"))
    var first = doc.text(doc.child(rows, 0))
    var last = doc.text(doc.child(rows, n - 1))
    var h = UInt64(n) * 257 + UInt64(head.as_bytes()[0])
    h = h * 257 + UInt64(first.as_bytes()[0])
    return h * 257 + UInt64(last.as_bytes()[0])


def _case(n: Int) raises:
    var names = List[String](capacity=n)
    for i in range(n):
        names.append(String('"') + chr(97 + i % 23) + '"')
    var text = (
        String('{"rows":[') + StringSpan(",").join(names) + '],"head":"z"}'
    )
    var doc = JSONDocument(text.as_bytes())
    var a = JSONDocument('"x"'.as_bytes())
    var b = JSONDocument('"y"'.as_bytes())
    var plan = _steps(a, b)
    var reps = max(2, 1024 // n)
    comptime for mode in range(7):

        def run() raises {a, b, plan, doc} -> UInt64:
            comptime if mode == 6:
                var steps = _steps(a, b)
                keep(steps)
                return UInt64(len(steps))
            else:
                var result: JSONDocument
                comptime if mode == 0:
                    result = doc.copy()
                elif mode == 1:
                    result = json_add(doc, "/rows/-", a)
                elif mode == 2:
                    result = json_copy(doc, "/rows/0", "/rows/-")
                elif mode == 3:
                    result = json_move(doc, "/rows/0", "/rows/-")
                elif mode == 4:
                    result = json_apply(doc, plan)
                else:
                    result = json_move(doc, "/rows/0", "/head")
                keep(result)
                return _consume(result)

        var expected = UInt64(5)
        comptime if mode != 6:
            var count = n + Int(mode in (1, 2, 4)) - Int(mode == 5)
            var head = 97 if mode == 5 else 122
            var first = 121 if mode == 4 else 98 if mode in (3, 5) else 97
            var last = (
                120 if mode
                == 1 else 97 if mode
                in (2, 3, 4) else 97 + (n - 1) % 23
            )
            expected = UInt64(((count * 257 + head) * 257 + first) * 257 + last)
        assert_equal(run(), expected)
        for sample in range(-2, 7):
            measure(mode, n, 1, sample, run, repetitions=reps)


def main() raises:
    header()
    for n in [3, 17, 257, 4099]:
        _case(n)
