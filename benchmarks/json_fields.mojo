"""Select two direct numeric members from each record, skipping an array."""

from std.testing import assert_equal
from std.benchmark import keep, black_box
from std.collections import ImmSpan
from std.time import perf_counter_ns
from datastructures import JSONFieldStream, JSONFieldPart, JSONDocument
from timing import header, report


def _document(n: Int, variant: Int, wide: Bool) -> String:
    var text = String("[")
    for i in range(n):
        if i:
            text.write(",")
        var k = i + variant
        text.write('{"id":', k, ',"skip":[{"id":999}')
        if wide:
            for j in range(32):
                text.write(",", j)
        text.write('],"\\u0076":', 13 * k % 97, "}")
    text.write("]")
    return text^


def _walk(
    mut query: JSONFieldStream,
    data: ImmSpan[UInt8, _],
    step: Int,
    emit: Some[def(Int, Int, Int)],
) raises:
    var result = 0
    for start in range(0, len(data), step):

        def visit(item: JSONFieldPart) {data, emit, mut result}:
            for i in range(item.start, item.end):
                result = 10 * result + Int(data[i]) - 48
            if item.is_final:
                emit(item.record, item.field, result)
                result = 0

        query.feed(data[start : min(len(data), start + step)], visit)
    query.finish()


def _tree(data: ImmSpan[UInt8, _], emit: Some[def(Int, Int, Int)]) raises:
    var doc = JSONDocument(data, 8)
    for i in range(doc.child_count(0)):
        var parent = doc.child(0, i)
        emit(i, 0, Int(doc.number(doc.member(parent, String("id")))))
        emit(i, 1, Int(doc.number(doc.member(parent, String("v")))))


def _check(
    mut query: JSONFieldStream,
    data: ImmSpan[UInt8, _],
    n: Int,
    variant: Int,
    step: Int,
) raises:
    var values = List[Int]()
    var model = List[Int]()
    var order = List[Int]()

    def collect(i: Int, field: Int, value: Int) {mut values, mut order}:
        order.append(2 * i + field)
        values.append(value)

    def reference(i: Int, field: Int, value: Int) {mut model}:
        model.append(value)

    query.reset()
    _walk(query, data, step, collect)
    _tree(data, reference)
    assert_equal(values, model)
    assert_equal(len(model), 2 * n)
    for i in range(2 * n):
        assert_equal(order[i], i)
        var k = i // 2 + variant
        assert_equal(values[i], k if i % 2 == 0 else (13 * k) % 97)


def _bench(n: Int, wide: Bool, step: Int, label: StringSpan) raises:
    var names: List[String] = ["id", "v"]
    var query = JSONFieldStream(names, 8)
    var inputs = List[String]()
    for k in range(2):
        var text = _document(n, k, wide)
        _check(query, text.as_bytes(), n, k, step)
        inputs.append(text^)
    var turns = max(2, min(1024, 32768 // inputs[0].byte_length()))
    for sample in range(-2, 7):
        var check = 0

        def add(i: Int, field: Int, value: Int) {mut check}:
            check += i + (1 + field) * value

        var start = perf_counter_ns()
        for i in range(turns):
            query.reset()
            _walk(query, black_box(inputs[i % 2].as_bytes()), step, add)
        report(
            label, n, "scalar", sample, turns, perf_counter_ns() - start, check
        )
        check = 0
        start = perf_counter_ns()
        for i in range(turns):
            var fresh = JSONFieldStream(names, 8)
            _walk(fresh, black_box(inputs[i % 2].as_bytes()), step, add)
        report(
            label, n, "rebuild", sample, turns, perf_counter_ns() - start, check
        )
        check = 0
        start = perf_counter_ns()
        for i in range(turns):
            _tree(black_box(inputs[i % 2].as_bytes()), add)
        report(
            label, n, "tree", sample, turns, perf_counter_ns() - start, check
        )


def main() raises:
    header()
    for n in [1, 16, 128, 1024]:
        _bench(n, False, 7, "fields-small-7")
        _bench(n, False, 4096, "fields-small-4096")
        _bench(n, True, 7, "fields-wide-7")
        _bench(n, True, 4096, "fields-wide-4096")
