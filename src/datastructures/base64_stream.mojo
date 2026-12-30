"""Incremental byte transformations. See docs/base64.md."""
from std.collections import ImmSpan, MutSpan
from .byte_stream import ByteStreamError, StreamProgress


enum Base64Alphabet(Equatable, ImplicitlyCopyable, Writable):
    """Standard (+ and /) or URL-safe (- and _) final symbols."""

    case standard
    case url

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


struct _Pending(Copyable, Movable):
    # At most one group of output waits for space in the next window.
    var data: SIMD[DType.uint8, 4]
    var first: Int
    var end: Int

    def __init__(out self):
        self.data = 0
        self.first = 0
        self.end = 0

    def empty(self) -> Bool:
        return self.first == self.end

    def write(mut self, output: MutSpan[UInt8, _], mut pos: Int):
        while self.first < self.end and pos < len(output):
            output[pos] = self.data[self.first]
            pos += 1
            self.first += 1


def _symbol[alphabet: Base64Alphabet](index: UInt32) -> UInt8:
    if index < 26:
        return UInt8(index + 65)
    if index < 52:
        return UInt8(index + 71)
    if index < 62:
        return UInt8(index - 4)
    comptime if alphabet == Base64Alphabet.url:
        return 45 if index == 62 else 95
    else:
        return 43 if index == 62 else 47


struct Base64Encoder[alphabet: Base64Alphabet = Base64Alphabet.standard](
    Copyable, Movable
):
    """Padded encoder. Copies snapshot input, output and closing state.

    O(1) storage. Use disjoint input and output windows. No span is retained.
    """

    var _bits: UInt32
    var _count: Int
    var _pending: _Pending
    var _finishing: Bool

    def __init__(out self):
        """Start an empty message in O(1)."""
        self._bits = 0
        self._count = 0
        self._pending = _Pending()
        self._finishing = False

    def closed(self) -> Bool:
        """Whether finish has drained the entire result. O(1)."""
        return self._finishing and self._pending.empty()

    def _emit(mut self):
        var bits = self._bits << UInt32(8 * (3 - self._count))
        self._pending.first = 0
        self._pending.end = 4
        self._pending.data[0] = _symbol[Self.alphabet](bits >> 18)
        self._pending.data[1] = _symbol[Self.alphabet]((bits >> 12) & 63)
        self._pending.data[2] = (
            _symbol[Self.alphabet]((bits >> 6) & 63) if self._count >= 2 else 61
        )
        self._pending.data[3] = (
            _symbol[Self.alphabet](bits & 63) if self._count == 3 else 61
        )
        self._count = 0
        self._bits = 0

    def feed(
        mut self, data: ImmSpan[UInt8, _], output: MutSpan[UInt8, _]
    ) raises ByteStreamError -> StreamProgress:
        """Drain pending output and process prefixes in O(1+read+written).

        Empty output consumes nothing. Empty input can drain output.
        Retry unread input. After finishing starts raise closed.
        """
        if self._finishing:
            raise ByteStreamError.closed()
        var i = 0
        var pos = 0
        self._pending.write(output, pos)
        while pos < len(output) and i < len(data):
            self._bits = (self._bits << 8) | UInt32(data[i])
            self._count += 1
            i += 1
            if self._count == 3:
                self._emit()
                self._pending.write(output, pos)
        return StreamProgress(i, pos)

    def finish(
        mut self, output: MutSpan[UInt8, _]
    ) raises ByteStreamError -> Int:
        """End input, pad and drain. Return bytes written in O(1).

        Empty windows still end input. Retry until closed, then further
        calls raise closed. Empty input produces no bytes.
        """
        if self.closed():
            raise ByteStreamError.closed()
        self._finishing = True
        if self._count:
            self._emit()
        var pos = 0
        self._pending.write(output, pos)
        return pos


union Base64Error(Equatable, ImplicitlyCopyable, Writable):
    """Absolute input position and progress before the rejected byte."""

    case invalid_byte(Int, StreamProgress)
    case invalid_padding(Int, StreamProgress)
    case noncanonical(Int, StreamProgress)
    case overflow(StreamProgress)
    case incomplete(Int)
    case closed()


def _value[alphabet: Base64Alphabet](c: UInt8) -> Int:
    if 65 <= c <= 90:
        return Int(c) - 65
    if 97 <= c <= 122:
        return Int(c) - 71
    if 48 <= c <= 57:
        return Int(c) + 4
    comptime FIRST: UInt8 = 45 if alphabet == Base64Alphabet.url else 43
    comptime SECOND: UInt8 = 95 if alphabet == Base64Alphabet.url else 47
    if c == FIRST:
        return 62
    if c == SECOND:
        return 63
    return -1


struct Base64Decoder[alphabet: Base64Alphabet = Base64Alphabet.standard](
    Copyable, Movable
):
    """Strict padded Base64 with bounded output and absolute input offsets.

    Copies snapshot all state in O(1). Spans must be disjoint and are
    never retained. Malformed input closes the stream permanently.
    """

    var _bits: UInt32
    var _count: Int
    var _offset: Int
    var _need_pad: Bool
    var _padded: Bool
    var _finishing: Bool
    var _pending: _Pending

    def __init__(out self):
        """Start an empty message in O(1) time and space."""
        self._bits = 0
        self._count = 0
        self._offset = 0
        self._need_pad = False
        self._padded = False
        self._finishing = False
        self._pending = _Pending()

    def closed(self) -> Bool:
        """Return whether drained after finish or failed. O(1)."""
        return self._finishing and self._pending.empty()

    def _emit(mut self):
        var bits = self._bits << UInt32(6 * (4 - self._count))
        self._pending.first = 0
        self._pending.end = self._count - 1
        self._pending.data[0] = UInt8(bits >> 16)
        self._pending.data[1] = UInt8((bits >> 8) & 255)
        self._pending.data[2] = UInt8(bits & 255)
        self._bits = 0
        self._count = 0

    def feed(
        mut self, data: ImmSpan[UInt8, _], output: MutSpan[UInt8, _]
    ) raises Base64Error -> StreamProgress:
        """Consume and write prefixes in O(1+read+written).

        Empty output consumes nothing. Empty input can drain pending
        output. Retry the unread suffix. Report errors with prior progress.
        Feeding after finishing starts raises closed.
        """
        if self._finishing:
            raise Base64Error.closed()
        var i = 0
        var pos = 0
        self._pending.write(output, pos)
        while i < len(data) and pos < len(output):
            var c = data[i]
            var progress = StreamProgress(i, pos)
            if self._offset == Int.max:
                self._finishing = True
                raise Base64Error.overflow(progress)
            if self._padded or (self._need_pad and c != 61):
                self._finishing = True
                raise Base64Error.invalid_padding(self._offset, progress)
            if c == 61:
                if self._count < 2:
                    self._finishing = True
                    raise Base64Error.invalid_padding(self._offset, progress)
                var mask: UInt32 = 15 if self._count == 2 else 3
                if self._bits & mask:
                    self._finishing = True
                    raise Base64Error.noncanonical(self._offset - 1, progress)
                if self._count == 2 and not self._need_pad:
                    self._need_pad = True
                else:
                    self._need_pad = False
                    self._padded = True
                    self._emit()
            else:
                var index = _value[Self.alphabet](c)
                if index < 0:
                    self._finishing = True
                    raise Base64Error.invalid_byte(self._offset, progress)
                self._bits = (self._bits << 6) | UInt32(index)
                self._count += 1
                if self._count == 4:
                    self._emit()
            i += 1
            self._offset += 1
            self._pending.write(output, pos)
        return StreamProgress(i, pos)

    def finish(mut self, output: MutSpan[UInt8, _]) raises Base64Error -> Int:
        """End input, drain and return bytes written in O(1).

        Incomplete groups raise at end offset. Empty input succeeds.
        Retry until closed even with empty windows. Further calls raise.
        """
        if self.closed():
            raise Base64Error.closed()
        self._finishing = True
        if self._count:
            raise Base64Error.incomplete(self._offset)
        var pos = 0
        self._pending.write(output, pos)
        return pos
