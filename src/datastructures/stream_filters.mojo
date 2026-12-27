"""Incremental byte newlines and statistics with bounded state."""
from std.sys import simd_width_of
from std.bit import count_trailing_zeros, pop_count
from ._lane_mask import _lane_mask
from std.collections import ImmSpan, MutSpan
from .byte_stream import ByteSource, ByteSink, StreamProgress, ByteStreamError
from .stream_text import LineEnding


def _width[w: Int]():
    comptime assert w in (
        1,
        8,
        16,
        32,
        64,
    ), "byte filter width must be 1, 8, 16, 32 or 64"


struct NewlineFilter(Copyable, Movable):
    """Convert CR, LF and CRLF to one chosen ending with fixed storage.

    Copies snapshot pending input and output and the closing state.
    No spans are retained. Pass disjoint input and output windows.
    """

    var _ending: LineEnding
    var _cr: Bool
    var _lf: Bool
    var _finishing: Bool
    var _closed: Bool

    def __init__(out self, ending: LineEnding) raises ByteStreamError:
        """Choose lf, cr or crlf. Reject eof as an output ending."""
        if ending == LineEnding.eof:
            raise ByteStreamError.invalid_ending()
        self._ending = ending
        self._cr = False
        self._lf = False
        self._finishing = False
        self._closed = False

    def closed(self) -> Bool:
        """True when finish has drained every pending byte."""
        return self._closed

    def _emit(mut self, output: MutSpan[UInt8, _], mut pos: Int):
        output[pos] = 10 if self._ending == LineEnding.lf else 13
        pos += 1
        if self._ending == LineEnding.crlf:
            if pos < len(output):
                output[pos] = 10
                pos += 1
            else:
                self._lf = True

    def feed[
        w: Int = 16
    ](
        mut self, data: ImmSpan[UInt8, _], output: MutSpan[UInt8, _]
    ) raises ByteStreamError -> StreamProgress:
        """Consume and write prefixes in O(1+read+written).

        Preserve an unresolved input CR across empty chunks. A full
        destination can leave the LF of an output CRLF for a later call.
        Retry with the unread suffix. A zero capacity consumes nothing.
        """
        _width[w]()
        if self._finishing:
            raise ByteStreamError.closed()
        var i = 0
        var pos = 0
        if self._lf and output:
            output[0] = 10
            pos = 1
            self._lf = False
        while i < len(data) and pos < len(output):
            if self._cr:
                self._cr = False
                i += Int(data[i] == 10)
                self._emit(output, pos)
                continue
            comptime if w in (8, 16, 32, 64):
                if i <= len(data) - w and pos <= len(output) - w:
                    # SAFETY: the checks establish a full readable group
                    # and enough room for every byte of a literal run.
                    var bytes = data.unsafe_ptr().unsafe_load[width=w](i)
                    var mask = _lane_mask(bytes.eq(10) | bytes.eq(13))
                    if not mask:
                        output.unsafe_ptr().unsafe_store[width=w](pos, bytes)
                        pos += w
                        i += w
                        continue
                    var run = Int(count_trailing_zeros(mask))
                    if run:
                        output[pos : pos + run].copy_from(data[i : i + run])
                        pos += run
                        i += run
            var c = data[i]
            i += 1
            if c == 13:
                self._cr = True
            elif c == 10:
                self._emit(output, pos)
            else:
                output[pos] = c
                pos += 1
        return StreamProgress(i, pos)

    def finish(
        mut self, output: MutSpan[UInt8, _]
    ) raises ByteStreamError -> Int:
        """End input and drain up to two bytes. Retry until closed().

        A zero-length output still marks end of input. Once fully
        closed, repeated calls raise closed(). O(1) time and space.
        """
        if self._closed:
            raise ByteStreamError.closed()
        self._finishing = True
        var pos = 0
        if output:
            if self._lf:
                output[0] = 10
                pos = 1
                self._lf = False
            elif self._cr:
                self._cr = False
                self._emit(output, pos)
        self._closed = not (self._cr or self._lf)
        return pos


@fieldwise_init
struct StreamCounts(Equatable, ImplicitlyCopyable, Writable):
    """Byte and LF counts plus separate counts for all three kinds of break."""

    var characters: Int
    var lines: Int
    var lf: Int
    var cr: Int
    var crlf: Int
    var final_newline: Bool

    def mixed(self) -> Bool:
        """Return whether two or more kinds of line ending were observed."""
        return Int(self.lf > 0) + Int(self.cr > 0) + Int(self.crlf > 0) > 1


struct StreamCounter(Copyable, Movable):
    """Track bytes and newline conventions without retaining input.

    Copies preserve counters, closing status and any trailing CR.
    Use constant space and O(1) work except during feed.
    """

    var _value: StreamCounts
    var _pending: Bool
    var _closed: Bool

    def __init__(
        out self, *, characters: Int = 0, lines: Int = 0
    ) raises ByteStreamError:
        """Start raw byte and LF counts at nonnegative offsets."""
        if min(characters, lines) < 0:
            raise ByteStreamError.negative_count()
        self._value = StreamCounts(characters, lines, 0, 0, 0, False)
        self._pending = False
        self._closed = False

    def snapshot(self) -> StreamCounts:
        """Return the raw totals and resolved endings, excluding a pending CR.
        """
        return self._value

    def feed[
        w: Int = min(64, simd_width_of[UInt8]())
    ](mut self, data: ImmSpan[UInt8, _]) raises ByteStreamError:
        """Process n bytes in O(n+1). Overflow preserves all state."""
        _width[w]()
        if self._closed:
            raise ByteStreamError.closed()
        if len(data) > Int.max - self._value.characters:
            raise ByteStreamError.overflow()
        var c = self._value
        var pending = self._pending
        var lines = 0
        var i = 0
        comptime for size in [64, 32, 16, 8]:
            comptime if size <= w:
                while i <= len(data) - size:
                    # SAFETY: only complete groups are loaded.
                    var group = data.unsafe_ptr().unsafe_load[width=size](i)
                    var lf = _lane_mask(group.eq(10))
                    var cr = _lane_mask(group.eq(13))
                    var pairs = Int(
                        pop_count(lf & ((cr << 1) | UInt64(pending)))
                    )
                    var last = Bool(cr >> UInt64(size - 1))
                    var breaks = Int(pop_count(lf))
                    lines += breaks
                    c.crlf += pairs
                    c.lf += breaks - pairs
                    c.cr += (
                        Int(pop_count(cr)) + Int(pending) - pairs - Int(last)
                    )
                    pending = last
                    i += size
        for b in data[i:]:
            if b == 10:
                lines += 1
                c.crlf += Int(pending)
                c.lf += Int(not pending)
            else:
                c.cr += Int(pending)
            pending = b == 13
        if lines > Int.max - c.lines:
            raise ByteStreamError.overflow()
        c.characters += len(data)
        c.lines += lines
        if data:
            c.final_newline = pending or data[len(data) - 1] == 10
        self._value = c
        self._pending = pending

    def finish(mut self) raises ByteStreamError -> StreamCounts:
        """Count a final lone CR and close. A second call raises closed()."""
        if self._closed:
            raise ByteStreamError.closed()
        self._value.cr += Int(self._pending)
        self._pending = False
        self._closed = True
        return self._value


def copy_filtered[
    w: Int = 16
](
    mut source: ByteSource[_],
    mut sink: ByteSink[_],
    mut filt: NewlineFilter,
    *,
    block: Int = 4096,
) raises ByteStreamError -> StreamProgress:
    """Convert remaining input and finish in O(1+read+written) time.

    Require a positive block and disjoint windows. On a full output,
    no_progress reports the committed prefix. Supply another sink to
    resume with the same source and filter. Use constant extra storage.
    """
    _width[w]()
    if block <= 0:
        raise ByteStreamError.invalid_block()
    var start = source.position()
    var out_start = sink.position()
    while source.remaining():
        var size = min(block, source.remaining())
        var p = filt.feed[w](
            source._data[source._at : source._at + size], sink._data[sink._at :]
        )
        if not (p.read or p.written):
            raise ByteStreamError.no_progress(
                source.position() - start, sink.position() - out_start
            )
        source._at += p.read
        sink._at += p.written
    var tail = filt.finish(sink._data[sink._at :])
    sink._at += tail
    if not filt.closed():
        raise ByteStreamError.no_progress(
            source.position() - start, sink.position() - out_start
        )
    return StreamProgress(
        source.position() - start, sink.position() - out_start
    )
