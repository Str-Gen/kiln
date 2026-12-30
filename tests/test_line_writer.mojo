"""Short destinations, ordered rewrite effects and ending policies."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    ByteStreamError,
    LineEnding,
    LineWriter,
    LineView,
    LineBreakPolicy,
    LineRewrite,
    CopyLine,
)


@fieldwise_init
struct Mirror(LineRewrite):
    var starts: List[Int]

    def rewrite(mut self, line: LineView[_], mut output: List[UInt8]):
        self.starts.append(line.start)
        for k in range(len(line.data)):
            output.append(line.data[len(line.data) - 1 - k])
        output.extend(line.data)


def _check[
    mode: LineBreakPolicy
](ending: LineEnding, tail: StringSpan, chunk: Int) raises:
    var writer = LineWriter[Mirror, mode](Mirror(List[Int]()))
    var data = List[UInt8]()
    var scratch = List[UInt8](length=chunk + 2, fill=244)
    var starts = List[Int]()
    for n in range(69):
        var expected = data.copy()
        expected.reverse()
        expected.extend(ImmSpan(data))
        if mode == LineBreakPolicy.preserve:
            expected.extend(tail.as_bytes())
        elif mode == LineBreakPolicy.terminate:
            expected.append(10)
        writer.stage(LineView(n, ImmSpan(data), ending))
        starts.append(n)
        assert_equal(writer.pending(), len(expected))
        data.append(UInt8(n * 3))
        var at = 0
        while writer.pending():
            assert_equal(writer.drain(MutSpan(scratch)[1:1]), 0)
            assert_equal(writer.pending(), len(expected) - at)
            with assert_raises(error=ByteStreamError.pending_output()):
                writer.stage(LineView(999, "oops".as_bytes(), LineEnding.lf))
            for i in range(len(scratch)):
                scratch[i] = 244
            var got = writer.drain(MutSpan(scratch)[1 : chunk + 1])
            assert_equal(got, min(chunk, len(expected) - at))
            assert_equal(
                ImmSpan(scratch)[1 : got + 1], ImmSpan(expected)[at : at + got]
            )
            at += got
            assert_equal(scratch[0], 244)
            for i in range(got + 1, chunk + 2):
                assert_equal(scratch[i], 244)
        assert_equal(at, len(expected))
        assert_equal(writer.drain(MutSpan(scratch)), 0)
    assert_equal(writer^.take_rewrite().starts, starts)


def test_modes_and_short_writes() raises:
    comptime for mode in [
        LineBreakPolicy.preserve,
        LineBreakPolicy.terminate,
        LineBreakPolicy.suppress,
    ]:
        for chunk in [1, 3, 16, 67]:
            _check[mode](LineEnding.lf, "\n", chunk)
            _check[mode](LineEnding.cr, "\r", chunk)
            _check[mode](LineEnding.crlf, "\r\n", chunk)
            _check[mode](LineEnding.eof, "", chunk)


def test_pending_copy_and_default() raises:
    var writer = LineWriter(CopyLine())
    var data: List[UInt8] = [255, 0, 13, 65]
    writer.stage(LineView(19, ImmSpan(data), LineEnding.crlf))
    data.clear()
    var buf = List[UInt8](length=4, fill=128)
    assert_equal(writer.drain(MutSpan(buf)[:2]), 2)
    assert_equal(buf, [UInt8(255), 0, 128, 128])
    var saved = writer.copy()
    assert_equal(writer.drain(MutSpan(buf)), 4)
    assert_equal(buf, [UInt8(13), 65, 13, 10])
    writer.stage(LineView(99, "".as_bytes(), LineEnding.eof))
    assert_equal(writer.pending(), 0)
    assert_equal(saved.pending(), 4)
    assert_equal(saved.drain(MutSpan(buf)), 4)
    assert_equal(buf, [UInt8(13), 65, 13, 10])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
