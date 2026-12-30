"""Incremental LF splitting and ordered byte filters."""

from std.collections import ImmSpan
from ._lane_search import _Equals, _find_lane
from .byte_stream import ByteStreamError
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

    def finish(mut self):
        """Seal and decide once on any new tail. Preserve a pending match."""
        var pending = self.ready()
        self._reader.finish()
        if not pending:
            self._consider()
