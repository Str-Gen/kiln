"""Differential checks across every short input split and output window."""
from std.collections import ImmSpan, MutSpan
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import (
    ByteStreamError,
    StreamProgress,
    LineFilter,
    LineBreakPolicy,
    LinePredicate,
    LineRewrite,
    LineEnding,
    LineView,
    LineRecord,
    AllLines,
    CopyLine,
)
from line_filter_model import sample, split


@fieldwise_init
struct Select(LinePredicate):
    var starts: List[Int]

    def accept(mut self, line: LineView[_]) -> Bool:
        self.starts.append(line.start)
        return not len(line.data) or line.data[0] != 13


@fieldwise_init
struct Edit(LineRewrite):
    var starts: List[Int]

    def rewrite(mut self, line: LineView[_], mut out: List[UInt8]):
        self.starts.append(line.start)
        if len(line.data) and line.data[0] == 0:
            return
        out.append(UInt8(len(self.starts)))
        out.extend(line.data)
        out.extend(line.data)


def _check[
    w: Int, m: LineBreakPolicy
](x: ImmSpan[UInt8, _], cut: Int, chunk: Int, lines: List[LineRecord]) raises:
    var f = LineFilter[Select, Edit, m, w](
        Select(List[Int]()), Edit(List[Int]())
    )
    var expected = List[UInt8]()
    var starts = List[Int]()
    var kept = List[Int]()
    for line in lines:
        starts.append(line.start)
        if len(line.data) and line.data[0] == 13:
            continue
        kept.append(line.start)
        if not len(line.data) or line.data[0] != 0:
            expected.append(UInt8(len(kept)))
            for _ in range(2):
                for b in line.data:
                    expected.append(b)
        if m == LineBreakPolicy.terminate or (
            m == LineBreakPolicy.preserve and line.ending == LineEnding.lf
        ):
            expected.append(10)
    var seen = List[UInt8]()
    var out = List[UInt8](length=chunk + 2, fill=54)
    var at = 0
    for end in [cut, len(x)]:
        assert_equal(f.feed(x[at:end], MutSpan(out)[:0]), StreamProgress(0, 0))
        while at < end:
            for i in range(len(out)):
                out[i] = 54
            var progress = f.feed(x[at:end], MutSpan(out)[1 : 1 + chunk])
            assert_true(progress.read > 0 or progress.written > 0)
            assert_true(0 <= progress.read <= end - at)
            assert_true(0 <= progress.written <= chunk)
            at += progress.read
            assert_equal(f.consumed(), at)
            assert_equal(out[0], 54)
            seen.extend(ImmSpan(out)[1 : progress.written + 1])
            for i in range(1 + progress.written, chunk + 2):
                assert_equal(out[i], 54)
    assert_equal(f.finish(MutSpan(out)[:0]), 0)
    assert_equal(len(seen) + f.pending(), len(expected))
    assert_equal(f.closed(), len(seen) == len(expected))
    with assert_raises(error=ByteStreamError.closed()):
        _ = f.feed(x[:0], MutSpan(out))
    while not f.closed():
        var pending = f.pending()
        var n = f.finish(MutSpan(out)[1 : 1 + chunk])
        assert_equal(n, min(pending, chunk))
        assert_true(n > 0)
        seen.extend(ImmSpan(out)[1 : n + 1])
    assert_equal(f.finish(MutSpan(out)), 0)
    assert_equal(seen, expected)
    var (decisions, edits) = f^.take_policies()
    assert_equal(decisions.starts, starts)
    assert_equal(edits.starts, kept)


def test_all_boundaries() raises:
    for n in range(6):
        for bits in range(4**n):
            var data = sample(bits, n)
            var x = ImmSpan(data)[1 : n + 1]
            var model = split(x)
            for i in range(n + 1):
                for capacity in [1, 2, 7]:
                    comptime for m in [
                        LineBreakPolicy.preserve,
                        LineBreakPolicy.terminate,
                        LineBreakPolicy.suppress,
                    ]:
                        _check[1, m](x, i, capacity, model)
                        _check[4, m](x, i, capacity, model)


def test_pending_and_sealed_snapshots() raises:
    var f = LineFilter(AllLines(), CopyLine())
    var output = List[UInt8](length=8, fill=255)
    assert_equal(
        f.feed("abc\ndef".as_bytes(), MutSpan(output)[:1]), StreamProgress(4, 1)
    )
    var saved = f.copy()
    assert_equal(f.pending(), 3)
    assert_equal(
        f.feed("".as_bytes(), MutSpan(output)[1:]), StreamProgress(0, 3)
    )
    assert_equal(
        f.feed("def".as_bytes(), MutSpan(output)[4:]), StreamProgress(3, 0)
    )
    assert_equal(f.finish(MutSpan(output)[4:5]), 1)
    var sealed = f.copy()
    assert_equal(f.finish(MutSpan(output)[5:]), 2)
    assert_equal(ImmSpan(output)[:7], StringSpan("abc\ndef").as_bytes())
    assert_equal(output[7], 255)
    with assert_raises(error=ByteStreamError.closed()):
        _ = sealed.feed("X".as_bytes(), MutSpan(output))
    assert_equal(sealed.finish(MutSpan(output)), 2)
    assert_equal(ImmSpan(output)[:2], StringSpan("ef").as_bytes())
    assert_equal(saved.finish(MutSpan(output)), 3)
    assert_equal(ImmSpan(output)[:3], StringSpan("bc\n").as_bytes())


def test_large_identity() raises:
    var data = List[UInt8](length=8195, fill=255)
    for i in range(1, len(data), 131):
        data[i] = 10
    var x = ImmSpan(data)[1 : len(data) - 1]
    comptime for w in [1, 2, 4, 8, 16, 32, 64]:
        var f = LineFilter[AllLines, CopyLine, LineBreakPolicy.preserve, w](
            AllLines(), CopyLine()
        )
        var out = List[UInt8](length=len(x) + 2, fill=64)
        var at = 0
        var used = 0
        while at < len(x):
            var p = f.feed(
                x[at : min(at + 193, len(x))],
                MutSpan(out)[1 + used : min(1 + used + 83, len(out))],
            )
            assert_true(p.read + p.written > 0)
            at += p.read
            used += p.written
        used += f.finish(MutSpan(out)[1 + used :])
        assert_equal(used, len(x))
        assert_equal(ImmSpan(out)[1 : used + 1], x)
        assert_equal(out[0], 64)
        assert_equal(out[len(out) - 1], 64)


def test_fitting_copy_keeps_only_the_tail() raises:
    for n in [0, 1, 7, 31, 64, 129, 8193]:
        var data = List[UInt8](length=n + 7, fill=241)
        data[1] = 10
        data[2] = 13
        data[3] = 10
        data[4 + n] = 10
        var output = List[UInt8](length=n + 10, fill=9)
        comptime for w in [1, 16, 64]:
            var f = LineFilter[Select, CopyLine, LineBreakPolicy.preserve, w](
                Select(List[Int]()), CopyLine()
            )
            var x = ImmSpan(data)[1 : n + 5]
            var y = MutSpan(output)[1 : n + 5]
            var in_cap = f._lines._reader._data.capacity()
            var out_cap = f._writer._data.capacity()
            var p = f.feed(x, y)
            assert_equal(p, StreamProgress(n + 4, n + 2))
            assert_equal(f._lines._reader._data.capacity(), in_cap)
            assert_equal(f._writer._data.capacity(), out_cap)
            assert_equal(y[0], 10)
            assert_equal(ImmSpan(y)[1 : n + 2], x[3:])
            var more = f.feed("x\ny".as_bytes(), y)
            assert_equal(more, StreamProgress(3, 2))
            assert_equal(y[0], 120)
            assert_equal(y[1], 10)
            assert_equal(f.finish(y), 1)
            assert_equal(y[0], 121)
            var (predicate, _) = f^.take_policies()
            assert_equal(predicate.starts, [0, 1, 3, n + 4, n + 6])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
