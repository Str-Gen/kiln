"""Order and cardinality of decisions across empty reads and retries."""
from std.collections import ImmSpan
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    LineSelector,
    LinePredicate,
    LineView,
    LineEnding,
    LineRecord,
    AllLines,
    ByteStreamError,
)
from line_filter_model import sample, split


@fieldwise_init
struct Decisions(LinePredicate):
    var starts: List[Int]
    var lengths: List[Int]
    var eof: Int

    def accept(mut self, line: LineView[_]) -> Bool:
        self.starts.append(line.start)
        self.lengths.append(len(line.data))
        self.eof += Int(line.ending == LineEnding.eof)
        return len(self.starts) % 2 == 1 and (
            not len(line.data) or line.data[0] != 13
        )


def _check[
    w: Int
](x: ImmSpan[UInt8, _], cut: Int, model: List[LineRecord]) raises:
    var reader = LineSelector[Decisions, w](
        Decisions(List[Int](), List[Int](), 0)
    )
    var seen = List[Int]()
    var at = 0
    for end in [cut, len(x)]:
        while at < end:
            var used = reader.feed(x[at:end])
            assert_true(0 < used <= end - at)
            at += used
            assert_equal(reader.consumed(), at)
            if reader.ready():
                assert_equal(reader.feed(x[at:end]), 0)
                var line = reader.current()
                assert_equal(line.ending, LineEnding.lf)
                assert_equal(line.data, x[line.start : at - 1])
                seen.append(line.start)
                reader.advance()
    reader.finish()
    reader.finish()
    if reader.ready():
        var last = reader.current()
        assert_equal(last.ending, LineEnding.eof)
        assert_equal(last.data, x[last.start :])
        seen.append(last.start)
        reader.advance()
    assert_true(reader.closed())
    reader.finish()
    var decisions = reader^.take_predicate()
    var expected = List[Int]()
    var tails = 0
    assert_equal(len(decisions.starts), len(model))
    for k in range(len(model)):
        assert_equal(decisions.starts[k], model[k].start)
        assert_equal(decisions.lengths[k], len(model[k].data))
        tails += Int(model[k].ending == LineEnding.eof)
        if k % 2 == 0 and (len(model[k].data) == 0 or model[k].data[0] != 13):
            expected.append(model[k].start)
    assert_equal(seen, expected)
    assert_equal(decisions.eof, tails)


def test_stateful_decisions() raises:
    for n in range(6):
        for bits in range(4**n):
            var data = sample(bits, n)
            var x = ImmSpan(data)[1 : n + 1]
            var model = split(x)
            for i in range(n + 1):
                _check[1](x, i, model)
                _check[4](x, i, model)


def test_sealing_pending_match() raises:
    var reader = LineSelector(Decisions(List[Int](), List[Int](), 0))
    assert_equal(reader.feed("\nignored".as_bytes()), 1)
    reader.finish()
    reader.finish()
    assert_equal(len(reader.current().data), 0)
    with assert_raises(error=ByteStreamError.closed()):
        _ = reader.feed("".as_bytes())
    reader.advance()
    assert_true(reader.closed())
    assert_equal(reader^.take_predicate().starts, [0])


def test_identity_and_copy() raises:
    var reader = LineSelector(AllLines())
    with assert_raises(error=ByteStreamError.no_line()):
        _ = reader.current()
    with assert_raises(error=ByteStreamError.no_line()):
        reader.advance()
    var text = StringSpan("a\n\nπ\ntail")
    var expected = text.splitlines()
    var fields = List[String]()
    var at = 0
    while at < len(text.as_bytes()):
        at += reader.feed(text.as_bytes()[at:])
        if reader.ready():
            fields.append(String(from_utf8=reader.current().data))
            reader.advance()
    var second = reader.copy()
    reader.finish()
    fields.append(String(from_utf8=reader.current().data))
    assert_equal(len(fields), len(expected))
    for i in range(len(fields)):
        assert_equal(StringSpan(fields[i]), expected[i])
    assert_equal(second.feed("!\n".as_bytes()), 2)
    assert_equal(second.current().data, StringSpan("tail!").as_bytes())


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
