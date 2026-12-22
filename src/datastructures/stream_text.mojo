"""Streaming text at byte and Unicode scalar boundaries. See docs/stream-text.md."""

from std.collections import ImmSpan


union TextStreamError(Equatable, ImplicitlyCopyable, Writable):
    """Absolute byte offsets for UTF-8. Truncation reports the end offset."""

    case invalid_utf8(Int)
    case truncated_utf8(Int)
    case negative_offset()
    case offset_overflow()
    case closed()


struct _UTF8State(ImplicitlyCopyable):
    var scalar: Int
    var needed: Int
    var low: UInt8
    var high: UInt8

    def __init__(out self):
        self.scalar = 0
        self.needed = 0
        self.low = 128
        self.high = 191

    def push(mut self, c: UInt8) -> Bool:
        if self.needed:
            if c < self.low or c > self.high:
                return False
            self.scalar = (self.scalar << 6) | Int(c & 63)
            self.needed -= 1
            self.low = 128
            self.high = 191
        elif c < 128:
            self.scalar = Int(c)
        elif c < 194 or c > 244:
            return False
        elif c < 224:
            self.scalar = Int(c & 31)
            self.needed = 1
        elif c < 240:
            self.scalar = Int(c & 15)
            self.needed = 2
            if c == 224:
                self.low = 160
            elif c == 237:
                self.high = 159
        else:
            self.scalar = Int(c & 7)
            self.needed = 3
            if c == 240:
                self.low = 144
            elif c == 244:
                self.high = 143
        return True


struct UTF8Validator(Copyable, Movable):
    """Validate strict UTF-8 incrementally with constant storage.

    Retain no input or borrows. Copies are independent snapshots. All
    operations except feed take O(1). Finish or a malformed scalar
    closes this instance until reset. Counts include complete scalars
    only. Offsets are absolute from the configured start.
    """

    var _state: _UTF8State
    var _at: Int
    var _valid: Int
    var _count: Int
    var _closed: Bool

    def __init__(out self):
        """Begin at byte zero."""
        self._state = _UTF8State()
        self._at = 0
        self._valid = 0
        self._count = 0
        self._closed = False

    def __init__(out self, *, start: Int) raises TextStreamError:
        """Begin at a nonnegative byte offset on a scalar boundary."""
        if start < 0:
            raise TextStreamError.negative_offset()
        self = Self()
        self._at = start
        self._valid = start

    def consumed(self) -> Int:
        """Absolute next byte offset, excluding any offending byte."""
        return self._at

    def valid_up_to(self) -> Int:
        """Absolute end of the last complete valid scalar, initially start."""
        return self._valid

    def scalar_count(self) -> Int:
        """Number of complete Unicode scalars since construction or reset."""
        return self._count

    def reset(mut self):
        """Discard all state and reopen at offset zero."""
        self = Self()

    def feed(mut self, data: ImmSpan[UInt8, _]) raises TextStreamError:
        """Consume a borrowed chunk, possibly empty, in O(1+len(data)).

        Check closed state and offset capacity before mutation. On a
        malformed byte close at that offset and preserve prefix counters.
        Allow a partial final scalar until more input or finish.
        """
        if self._closed:
            raise TextStreamError.closed()
        if len(data) > Int.max - self._at:
            raise TextStreamError.offset_overflow()
        for c in data:
            if not self._state.push(c):
                self._closed = True
                raise TextStreamError.invalid_utf8(self._at)
            self._at += 1
            if not self._state.needed:
                self._valid = self._at
                self._count += 1

    def finish(mut self) raises TextStreamError:
        """Close the stream. Empty succeeds. Report incomplete input at EOF."""
        if self._closed:
            raise TextStreamError.closed()
        self._closed = True
        if self._state.needed:
            raise TextStreamError.truncated_utf8(self._at)
