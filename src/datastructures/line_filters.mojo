"""Incremental LF splitting and ordered byte filters."""

from std.collections import ImmSpan, MutSpan
from ._lane_search import _Equals, _find_lane
from .byte_stream import ByteStreamError, StreamProgress, _move
from .stream_text import LineEnding, LineRecord


@fieldwise_init
struct LineView[o: ImmOrigin](ImplicitlyCopyable):
    """Borrow a payload until its owner is mutated, moved or dropped.

    The byte offset is absolute. Data excludes the terminator. Copies
    share the same read-only borrow in O(1) time and space.
    """

    var start: Int
    var data: ImmSpan[UInt8, Self.o]
    var ending: LineEnding

    def owned(self) -> LineRecord:
        """Copy even an empty payload independently in O(1+length) time and space.
        """
        var data = List[UInt8](capacity=len(self.data))
        data.extend(self.data)
        return LineRecord(self.start, data^, self.ending)


struct LineSplitter[width: Int = 1](Copyable, Movable):
    """Pull LF-delimited lines, treating CR and all other bytes as data.

    Retain one reusable buffer of O(1+longest line) bytes. Copies
    duplicate its current contents in O(1+length). Moves, construction
    and queries take O(1). No input borrow escapes feed.
    """

    var _data: List[UInt8]
    var _at: Int
    var _start: Int
    var _ready: Bool
    var _ending: LineEnding
    var _final: Bool

    def __init__(out self):
        """Begin at zero. Select a power of two through 64 for LF scans."""
        comptime assert Self.width in [1, 2, 4, 8, 16, 32, 64]
        self._data = List[UInt8]()
        self._at = 0
        self._start = 0
        self._ready = False
        self._ending = LineEnding.lf
        self._final = False

    def __init__(out self, *, start: Int) raises ByteStreamError:
        """Begin at a nonnegative absolute position or raise negative_count."""
        if start < 0:
            raise ByteStreamError.negative_count()
        self = Self()
        self._at = start
        self._start = start

    def consumed(self) -> Int:
        """Return the absolute offset of the next unread byte."""
        return self._at

    def ready(self) -> Bool:
        """Is one line waiting for advance?"""
        return self._ready

    def closed(self) -> Bool:
        """Has finish been called with no ready line left?"""
        return self._final and not self._ready

    def feed(mut self, data: ImmSpan[UInt8, _]) raises ByteStreamError -> Int:
        """Accept through the first LF. Return zero if ready or data is empty.

        Raise closed after finish or overflow if the next position
        would not fit. Both leave state unchanged. O(1+accepted) amortized
        for fixed width, plus previous length on reallocation.
        """
        if self._final:
            raise ByteStreamError.closed()
        if self._ready:
            return 0
        var n = _find_lane[Self.width, True](data, _Equals[.uint8](10))
        var used = n + Int(n < len(data))
        if used > Int.max - self._at:
            raise ByteStreamError.overflow()
        self._data.extend(data[:n])
        self._at += used
        self._ready = n < len(data)
        return used

    def current(
        self,
    ) raises ByteStreamError -> LineView[origin_of(self._data[0])]:
        """Borrow the ready line until mutation, or raise no_line."""
        if not self._ready:
            raise ByteStreamError.no_line()
        return self._view()

    def _view(self) -> LineView[origin_of(self._data[0])]:
        return LineView(self._start, ImmSpan(self._data), self._ending)

    def advance(mut self) raises ByteStreamError:
        """Discard the ready line in O(1) or raise no_line."""
        if not self._ready:
            raise ByteStreamError.no_line()
        self._discard()

    def _discard(mut self):
        self._data.clear()
        self._start = self._at
        self._ready = False

    def finish(mut self):
        """Seal in O(1). Offer a nonempty unterminated tail exactly once."""
        self._final = True
        if not self._ready and len(self._data):
            self._ending = LineEnding.eof
            self._ready = True

    def reset(mut self):
        """Discard all storage and restart at zero in O(1)."""
        self = Self()


trait LinePredicate(Deinitable, Movable):
    """Decide on each completed input line in order."""

    def accept(mut self, line: LineView[_]) -> Bool:
        """Return whether to retain this line. Borrow it only for the call."""
        ...


@fieldwise_init
struct AllLines(Copyable, LinePredicate):
    """Accept every line, including empty ones, in O(1)."""

    def accept(mut self, line: LineView[_]) -> Bool:
        return True


struct LineSelector[P: LinePredicate, width: Int = 1](
    Copyable where conforms_to(P, Copyable), Movable
):
    """Filter a LineSplitter in order, deciding only on newly ready lines.

    The same time, space and borrowing rules apply. Add the policy
    state and one decision per line. Copies duplicate the splitter
    and policy. Moves and construction also move the policy.
    """

    var _reader: LineSplitter[Self.width]
    var _predicate: Self.P

    def __init__(out self, var predicate: Self.P):
        """Begin at zero with an owned predicate."""
        self._reader = LineSplitter[Self.width]()
        self._predicate = predicate^

    def take_predicate(deinit self) -> Self.P:
        """Return the policy by move and discard any buffered line in O(1)."""
        return self._predicate^

    def consumed(self) -> Int:
        """Return the absolute next offset, counting rejected lines too."""
        return self._reader.consumed()

    def ready(self) -> Bool:
        """Is an accepted line ready?"""
        return self._reader.ready()

    def closed(self) -> Bool:
        """Has finish been called with no accepted line left?"""
        return self._reader.closed()

    def current(
        self,
    ) raises ByteStreamError -> LineView[origin_of(self._reader._data[0])]:
        """Borrow the accepted line until mutation, or raise no_line."""
        return self._reader.current()

    def advance(mut self) raises ByteStreamError:
        """Discard the accepted line, or raise no_line."""
        self._reader.advance()

    def _consider(mut self):
        if self.ready() and not self._predicate.accept(self._reader._view()):
            self._reader._discard()

    def feed(mut self, data: ImmSpan[UInt8, _]) raises ByteStreamError -> Int:
        """Consume through the first match. Return zero if ready or empty.

        Raise closed if sealed, or overflow if the entire chunk would
        exceed Int.max bytes in total. Check before any decisions.
        """
        if self._reader._final:
            raise ByteStreamError.closed()
        if len(data) > Int.max - self.consumed():
            raise ByteStreamError.overflow()
        var i = 0
        while i < len(data) and not self.ready():
            i += self._reader.feed(data[i:])
            self._consider()
        return i

    def _copy_fitting(
        mut self, data: ImmSpan[UInt8, _], destination: MutSpan[UInt8, _]
    ) -> Int:
        # Start on a line boundary. Every selected record (including
        # its LF) fits, so a decision can borrow the input directly.
        var start = self.consumed()
        var at = 0
        var written = 0
        while at < len(data):
            var end = at + _find_lane[Self.width, True](
                data[at:], _Equals[.uint8](10)
            )
            if end == len(data):
                self._reader._data.extend(data[at:])
                break
            var line = LineView(start + at, data[at:end], LineEnding.lf)
            if self._predicate.accept(line):
                written += _move(destination[written:], data[at : end + 1])
            at = end + 1
        self._reader._start = start + at
        self._reader._at = start + len(data)
        return written

    def finish(mut self):
        """Seal and decide once on any new tail. Preserve a pending match."""
        var pending = self.ready()
        self._reader.finish()
        if not pending:
            self._consider()


enum LineBreakPolicy(Equatable, ImplicitlyCopyable, Writable):
    """Keep the original ending, always add one LF, or add nothing."""

    case preserve
    case terminate
    case suppress


trait LineRewrite(Deinitable, Movable):
    """Produce one owned payload per line in order."""

    def rewrite(mut self, line: LineView[_], mut output: List[UInt8]):
        """Fill an empty list. Retain neither borrow. Leave room for the ending.
        """
        ...


@fieldwise_init
struct CopyLine(Copyable, LineRewrite):
    """Copy the payload in O(1+length), excluding its terminator."""

    def rewrite(mut self, line: LineView[_], mut output: List[UInt8]):
        output.extend(line.data)


struct LineWriter[
    R: LineRewrite, mode: LineBreakPolicy = LineBreakPolicy.preserve
](Copyable where conforms_to(R, Copyable), Movable):
    """Stage at most one rewrite and drain it without replaying effects.

    Retain space for the largest staged capacity plus policy state.
    Copies duplicate policy, cursor and staged bytes in O(1+length)
    plus the policy copy. Moves and construction move the policy.
    """

    var _rewrite: Self.R
    var _data: List[UInt8]
    var _at: Int

    def __init__(out self, var rewrite: Self.R):
        """Own the policy with no pending bytes."""
        self._rewrite = rewrite^
        self._data = List[UInt8]()
        self._at = 0

    def pending(self) -> Int:
        """Return the number of bytes still to drain in O(1)."""
        return len(self._data) - self._at

    def stage(mut self, line: LineView[_]) raises ByteStreamError:
        """Borrow for one rewrite or raise pending_output before any change.

        Add the selected ending even on empty results. Require the total
        length to fit a List. Amortized O(1) beyond the rewrite, plus
        its length if extending the list reallocates.
        """
        if self.pending():
            raise ByteStreamError.pending_output()
        self._stage(line)

    def _stage(mut self, line: LineView[_]):
        self._data.clear()
        self._at = 0
        self._rewrite.rewrite(line, self._data)
        comptime if Self.mode == LineBreakPolicy.terminate:
            self._data.append(10)
        elif Self.mode == LineBreakPolicy.preserve:
            if line.ending == LineEnding.crlf or line.ending == LineEnding.cr:
                self._data.append(13)
            if line.ending == LineEnding.crlf or line.ending == LineEnding.lf:
                self._data.append(10)

    def drain(mut self, destination: MutSpan[UInt8, _]) -> Int:
        """Write and consume the fitting prefix in O(1+written), possibly zero.
        """
        var n = _move(destination, ImmSpan(self._data)[self._at :])
        self._at += n
        return n

    def take_rewrite(deinit self) -> Self.R:
        """Move out the policy and discard any pending bytes in O(1)."""
        return self._rewrite^


struct LineFilter[
    P: LinePredicate,
    R: LineRewrite,
    mode: LineBreakPolicy = LineBreakPolicy.preserve,
    width: Int = 1,
](
    Copyable where conforms_to(P, Copyable) and conforms_to(R, Copyable),
    Movable,
):
    """Select and rewrite LF lines with resumable, bounded output.

    Retain one input and one output buffer plus both policies. Copy
    or move each as for LineSelector and LineWriter. For fixed width,
    total amortized work is O(calls+input+output) plus policy costs.
    Each result with its ending must fit a List.
    """

    var _lines: LineSelector[Self.P, Self.width]
    var _writer: LineWriter[Self.R, Self.mode]

    def __init__(out self, var predicate: Self.P, var rewrite: Self.R):
        """Own both policies and start empty in O(1) plus moves."""
        self._lines = LineSelector[Self.P, Self.width](predicate^)
        self._writer = LineWriter[Self.R, Self.mode](rewrite^)

    def consumed(self) -> Int:
        """Return the input byte count including rejected lines in O(1)."""
        return self._lines.consumed()

    def pending(self) -> Int:
        """Return the staged output remaining in O(1)."""
        return self._writer.pending()

    def closed(self) -> Bool:
        """Return whether input is sealed and output drained in O(1)."""
        return self._lines.closed() and not self.pending()

    def _stage_ready(mut self):
        # The next line is read only after draining all prior output.
        if self._lines.ready():
            self._writer._stage(self._lines._reader._view())
            self._lines._reader._discard()

    def feed(
        mut self, data: ImmSpan[UInt8, _], destination: MutSpan[UInt8, _]
    ) raises ByteStreamError -> StreamProgress:
        """Drain first, then consume while space remains. Borrow only for this call.

        Return exact progress including zero on a zero-capacity sink.
        After finish raise closed. If the full offered chunk would make
        total input exceed Int.max raise overflow. Neither error mutates.
        """
        if self._lines.closed():
            raise ByteStreamError.closed()
        if len(data) > Int.max - self.consumed():
            raise ByteStreamError.overflow()
        comptime if Self.R == CopyLine and Self.mode == LineBreakPolicy.preserve:
            if (
                len(data) <= len(destination)
                and not self.pending()
                and not len(self._lines._reader._data)
            ):
                return StreamProgress(
                    len(data), self._lines._copy_fitting(data, destination)
                )
        var written = self._writer.drain(destination)
        var read = 0
        while read < len(data) and written < len(destination):
            read += self._lines.feed(data[read:])
            self._stage_ready()
            written += self._writer.drain(destination[written:])
        return StreamProgress(read, written)

    def finish(mut self, destination: MutSpan[UInt8, _]) -> Int:
        """Seal even at zero capacity. Write a prefix and return its length.

        Repeat until closed. A new tail cannot coexist with an earlier
        staged line. Decide and rewrite at most once across all retries.
        """
        self._lines.finish()
        self._stage_ready()
        return self._writer.drain(destination)

    def take_policies(deinit self) -> Tuple[Self.P, Self.R]:
        """Discard the buffers in O(1) and move out both policies."""
        return (self._lines^.take_predicate(), self._writer^.take_rewrite())
