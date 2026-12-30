"""Incremental byte transformations. See docs/base64.md."""
from std.collections import ImmSpan, MutSpan
from std.memory import bitcast
from std.sys import Endian
from ._wire_groups import _ByteRoute, _load_packed, _wire_map, _write_packed
from .endian_batch import _reorder
from .byte_stream import ByteStreamError, StreamProgress


trait ByteTransform:
    """Process disjoint byte windows without retaining borrows.

    Keep progress within bounds. On two nonempty windows feed must
    advance or raise. Finish with space must produce bytes, close or
    raise. Implementations document their time and space bounds.
    """

    comptime Failure: ImplicitlyCopyable & Writable & Deinitable

    def feed(
        mut self, data: ImmSpan[UInt8, _], output: MutSpan[UInt8, _]
    ) raises Self.Failure -> StreamProgress:
        """Consume and write prefixes. Zero output does not consume input."""
        ...

    def finish(mut self, output: MutSpan[UInt8, _]) raises Self.Failure -> Int:
        """End input even on empty output. Return the number written."""
        ...

    def closed(self) -> Bool:
        """Report whether no further input or output is possible."""
        ...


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


def _group_width[w: Int]():
    comptime assert w in (1, 2, 4, 8, 16), "invalid Base64 group width"


@inline(.always)
def _encode_block[
    w: Int, alphabet: Base64Alphabet
](data: ImmSpan[UInt8, _], i: Int, output: MutSpan[UInt8, _], pos: Int):
    # Three big-endian bytes per lane. Ignore the extra high byte
    # supplied by expansion. Pack four sextets in little-endian order.
    var raw = _load_packed[3, 4, w, Endian.big, _ByteRoute.expand](
        data.unsafe_ptr(), i
    )
    var x = bitcast[.uint32, w](raw)
    var groups = (
        ((x >> 18) & 63)
        | ((x >> 4) & 0x3F00)
        | ((x << 10) & 0x3F0000)
        | ((x << 24) & 0x3F000000)
    )
    var index = bitcast[.uint8, 4 * w](_reorder[Endian.little](groups))
    comptime V = SIMD[DType.uint8, 4 * w]
    comptime first: UInt8 = 45 if alphabet == Base64Alphabet.url else 43
    comptime second: UInt8 = 95 if alphabet == Base64Alphabet.url else 47
    var tail = index.eq(62).select(V(first), V(second))
    var bytes = index.lt(26).select(
        index + 65,
        index.lt(52).select(index + 71, index.lt(62).select(index - 4, tail)),
    )
    # SAFETY: the caller checked room for all 4*w bytes.
    output.unsafe_ptr().unsafe_store[width=4 * w](pos, bytes)


@inline(.always)
def _decode_block[
    w: Int, alphabet: Base64Alphabet
](data: ImmSpan[UInt8, _], i: Int, output: MutSpan[UInt8, _], pos: Int) -> Bool:
    comptime V = SIMD[DType.uint8, 4 * w]
    comptime first: UInt8 = 45 if alphabet == Base64Alphabet.url else 43
    comptime second: UInt8 = 95 if alphabet == Base64Alphabet.url else 47
    # SAFETY: the caller checked all 4*w input and 3*w output bytes.
    var c = data.unsafe_ptr().unsafe_load[width=4 * w](i)
    var upper = c - 65
    var lower = c - 97
    var digit = c - 48
    var tail = c.eq(first).select(V(62), c.eq(second).select(V(63), V(255)))
    var indices = upper.lt(26).select(
        upper,
        lower.lt(26).select(lower + 26, digit.lt(10).select(digit + 52, tail)),
    )
    if not indices.lt(64).reduce_and():
        return False
    # Reverse the sextet packing. The wire mask discards the high byte.
    var x = _reorder[Endian.little](bitcast[.uint32, w](indices))
    var groups = (
        ((x & 63) << 18)
        | ((x & 0x3F00) << 4)
        | ((x & 0x3F0000) >> 10)
        | (x >> 24)
    )
    comptime mask = _wire_map[3, 4, w, Endian.big, _ByteRoute.pack]()
    var raw = bitcast[.uint8, 4 * w](groups).shuffle[mask=mask]()
    _write_packed[3, 4, w](output.unsafe_ptr(), pos, raw)
    return True


struct Base64Encoder[
    alphabet: Base64Alphabet = Base64Alphabet.standard,
    padded: Bool = True,
    width: Int = 1,
](ByteTransform, Copyable, Movable):
    """Incremental encoder, padded by default. Copies snapshot input, output and closing state.

    O(1) storage. Use disjoint input and output windows. No span is retained.
    """

    comptime Failure = ByteStreamError

    var _bits: UInt32
    var _count: Int
    var _pending: _Pending
    var _finishing: Bool

    def __init__(out self):
        """Start an empty message in O(1)."""
        _group_width[Self.width]()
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
        self._pending.end = 4 if Self.padded else self._count + 1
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
        comptime w = Self.width
        while pos < len(output) and i < len(data):
            comptime if w > 1:
                if (
                    self._count == 0
                    and len(data) - i >= 3 * w
                    and len(output) - pos >= 4 * w
                ):
                    _encode_block[w, Self.alphabet](data, i, output, pos)
                    i += 3 * w
                    pos += 4 * w
                    continue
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


struct Base64Decoder[
    alphabet: Base64Alphabet = Base64Alphabet.standard,
    allow_unpadded: Bool = False,
    width: Int = 1,
](ByteTransform, Copyable, Movable):
    """Strict Base64, padded by default, with bounded output and absolute input offsets.

    Copies snapshot all state in O(1). Spans must be disjoint and are
    never retained. Malformed input closes the stream permanently.
    """

    comptime Failure = Base64Error

    var _bits: UInt32
    var _count: Int
    var _offset: Int
    var _need_pad: Bool
    var _padded: Bool
    var _finishing: Bool
    var _pending: _Pending

    def __init__(out self):
        """Start an empty message in O(1) time and space."""
        _group_width[Self.width]()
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

    def _dirty_tail(self) -> Bool:
        # With two or three sextets the unused low bits must be zero.
        var mask: UInt32 = 15 if self._count == 2 else 3
        return (self._bits & mask) != 0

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
        comptime w = Self.width
        var scalar_tail = False
        while i < len(data) and pos < len(output):
            comptime if w > 1:
                if (
                    not scalar_tail
                    and self._count == 0
                    and not self._padded
                    and len(data) - i >= 4 * w
                    and len(output) - pos >= 3 * w
                    and self._offset <= Int.max - 4 * w
                ):
                    if _decode_block[w, Self.alphabet](data, i, output, pos):
                        i += 4 * w
                        self._offset += 4 * w
                        pos += 3 * w
                        continue
                    scalar_tail = True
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
                if self._dirty_tail():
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

        Optional bare tails require zero unused bits. Incomplete groups
        raise at end offset. Empty input succeeds.
        Retry until closed even with empty windows. Further calls raise.
        """
        if self.closed():
            raise Base64Error.closed()
        self._finishing = True
        if self._count:
            comptime if Self.allow_unpadded:
                if self._need_pad or self._count == 1:
                    raise Base64Error.incomplete(self._offset)
                if self._dirty_tail():
                    raise Base64Error.noncanonical(
                        self._offset - 1, StreamProgress(0, 0)
                    )
                self._emit()
            else:
                raise Base64Error.incomplete(self._offset)
        var pos = 0
        self._pending.write(output, pos)
        return pos
