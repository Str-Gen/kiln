"""Incremental byte transformations. See docs/base64.md."""
from std.collections import ImmSpan, MutSpan
from .byte_stream import ByteStreamError, StreamProgress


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


def _symbol(index: UInt32) -> UInt8:
    if index < 26:
        return UInt8(index + 65)
    if index < 52:
        return UInt8(index + 71)
    if index < 62:
        return UInt8(index - 4)
    return 43 if index == 62 else 47


struct Base64Encoder(Copyable, Movable):
    """Standard padded encoder. Copies snapshot input, output and closing state.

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
        self._pending.data[0] = _symbol(bits >> 18)
        self._pending.data[1] = _symbol((bits >> 12) & 63)
        self._pending.data[2] = (
            _symbol((bits >> 6) & 63) if self._count >= 2 else 61
        )
        self._pending.data[3] = _symbol(bits & 63) if self._count == 3 else 61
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
