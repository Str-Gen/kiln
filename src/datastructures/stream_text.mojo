"""Streaming text at byte and Unicode scalar boundaries. See docs/stream-text.md."""

from std.collections import ImmSpan, MutSpan
from std.sys import size_of


union TextStreamError(Equatable, ImplicitlyCopyable, Writable):
    """Absolute byte offsets for UTF-8. Truncation reports the end offset."""

    case invalid_utf8(Int)
    case truncated_utf8(Int)
    case negative_offset()
    case offset_overflow()
    case closed()
    case invalid_start()
    case invalid_stride()
    case out_of_bounds()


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


enum UnicodePolicy(Equatable, ImplicitlyCopyable, Writable):
    """Stop at errors, replace maximal subparts or follow Nowide consumption."""

    case strict
    case replace
    case nowide


enum TranscodeStatus(Equatable, ImplicitlyCopyable, Writable):
    """Only output_full needs additional destination capacity."""

    case complete
    case output_full
    case invalid_input


@fieldwise_init
struct TranscodeResult(ImplicitlyCopyable):
    """Absolute next source index and initialized output prefix in code units.

    On invalid input or a full output buffer the next scalar or malformed
    subpart remains unconsumed. Retry with this next index and a fresh sink.
    """

    var next: Int
    var written: Int
    var status: TranscodeStatus


def _read_utf8(data: ImmSpan[UInt8, _], start: Int) -> Tuple[Int, Int]:
    # Invalid returns -1 and the end of one maximal subpart.
    var state = _UTF8State()
    var i = start
    while i < len(data):
        if not state.push(data[i]):
            return (-1, max(i, start + 1))
        i += 1
        if not state.needed:
            return (state.scalar, i)
    return (-1, i)


def _read_utf16(data: ImmSpan[UInt16, _], start: Int) -> Tuple[Int, Int]:
    var a = Int(data[start])
    if a < 0xD800 or a > 0xDFFF:
        return (a, start + 1)
    if a <= 0xDBFF and start + 1 < len(data):
        var b = Int(data[start + 1])
        if 0xDC00 <= b and b <= 0xDFFF:
            return (0x10000 + ((a - 0xD800) << 10) + (b - 0xDC00), start + 2)
    return (-1, start + 1)


def _read_nowide(data: ImmSpan[UInt8, _], start: Int) -> Tuple[Int, Int]:
    # Nowide consumes a failed continuation, including an ASCII byte.
    # A full overlong, surrogate or out-of-range sequence, however,
    # consumes just its lead and retries all of its continuation bytes.
    var lead = Int(data[start])
    if lead < 128:
        return lead, start + 1
    if lead < 194 or lead > 244:
        return -1, start + 1
    var extra = 1 if lead < 224 else 2 if lead < 240 else 3
    var value = lead & ((1 << (6 - extra)) - 1)
    var i = start + 1
    for _ in range(extra):
        if i == len(data):
            return -1, i
        var c = Int(data[i])
        i += 1
        if (c & 192) != 128:
            return -1, i
        value = (value << 6) | (c & 63)
    if (
        (extra == 2 and value < 2048)
        or (extra == 3 and value < 65536)
        or 0xD800 <= value <= 0xDFFF
        or value > 0x10FFFF
    ):
        return -1, start + 1
    return value, i


def _transcode_width[w: Int]():
    comptime assert w in (1, 2, 4, 8, 16), "invalid transcoding width"


def _from_utf8[
    w: Int, dtype: DType
](
    data: ImmSpan[UInt8, _],
    output: MutSpan[Scalar[dtype], _],
    start: Int,
    policy: UnicodePolicy,
) raises TextStreamError -> TranscodeResult:
    _transcode_width[w]()
    if start < 0 or start > len(data):
        raise TextStreamError.invalid_start()
    var at = start
    var pos = 0
    while at < len(data):
        comptime if w > 1:
            if len(data) - at >= w and len(output) - pos >= w:
                # SAFETY: both full blocks fit. Every ASCII byte is
                # exactly one destination code unit in either encoding.
                var block = data.unsafe_ptr().unsafe_load[width=w](at)
                if block.lt(128).reduce_and():
                    output.unsafe_ptr().unsafe_store[width=w](
                        pos, block.cast[dtype]()
                    )
                    at += w
                    pos += w
                    continue
        var pair = _read_nowide(
            data, at
        ) if policy == UnicodePolicy.nowide else _read_utf8(data, at)
        var cp = pair[0]
        if cp < 0:
            if policy == UnicodePolicy.strict:
                return TranscodeResult(at, pos, TranscodeStatus.invalid_input)
            cp = 0xFFFD
        comptime if dtype == DType.uint16:
            if cp > 0xFFFF:
                if len(output) - pos < 2:
                    return TranscodeResult(at, pos, TranscodeStatus.output_full)
                cp -= 0x10000
                output[pos] = Scalar[dtype](0xD800 + (cp >> 10))
                cp = 0xDC00 + (cp & 1023)
                pos += 1
        if pos == len(output):
            return TranscodeResult(at, pos, TranscodeStatus.output_full)
        output[pos] = Scalar[dtype](cp)
        at = pair[1]
        pos += 1
    return TranscodeResult(at, pos, TranscodeStatus.complete)


def _to_utf8[
    w: Int, dtype: DType
](
    data: ImmSpan[Scalar[dtype], _],
    output: MutSpan[UInt8, _],
    start: Int,
    policy: UnicodePolicy,
) raises TextStreamError -> TranscodeResult:
    _transcode_width[w]()
    if start < 0 or start > len(data):
        raise TextStreamError.invalid_start()
    var at = start
    var pos = 0
    while at < len(data):
        comptime if w > 1:
            if len(data) - at >= w and len(output) - pos >= w:
                # SAFETY: both blocks fit. Narrow only ASCII code units.
                var block = data.unsafe_ptr().unsafe_load[width=w](at)
                if block.lt(128).reduce_and():
                    output.unsafe_ptr().unsafe_store[width=w](
                        pos, block.cast[DType.uint8]()
                    )
                    at += w
                    pos += w
                    continue
        var stop = at + 1
        var cp = Int(data[at])
        comptime if dtype == DType.uint16:
            cp, stop = _read_utf16(
                rebind[ImmSpan[UInt16, data.origin]](data), at
            )
            if (
                cp < 0
                and policy == UnicodePolicy.nowide
                and data[at] < 0xDC00
                and stop < len(data)
            ):
                # An attempted low surrogate belongs to the failed pair.
                stop += 1
        else:
            if cp > 0x10FFFF or 0xD800 <= cp <= 0xDFFF:
                cp = -1
        if cp < 0:
            if policy == UnicodePolicy.strict:
                return TranscodeResult(at, pos, TranscodeStatus.invalid_input)
            cp = 0xFFFD
        var space = len(output) - pos
        if cp < 128:
            if space == 0:
                return TranscodeResult(at, pos, TranscodeStatus.output_full)
            output[pos] = UInt8(cp)
            pos += 1
        elif cp < 2048:
            if space < 2:
                return TranscodeResult(at, pos, TranscodeStatus.output_full)
            output[pos] = UInt8(192 | (cp >> 6))
            output[pos + 1] = UInt8(128 | (cp & 63))
            pos += 2
        elif cp <= 65535:
            if space < 3:
                return TranscodeResult(at, pos, TranscodeStatus.output_full)
            output[pos] = UInt8(224 | (cp >> 12))
            output[pos + 1] = UInt8(128 | ((cp >> 6) & 63))
            output[pos + 2] = UInt8(128 | (cp & 63))
            pos += 3
        else:
            if space < 4:
                return TranscodeResult(at, pos, TranscodeStatus.output_full)
            output[pos] = UInt8(240 | (cp >> 18))
            output[pos + 1] = UInt8(128 | ((cp >> 12) & 63))
            output[pos + 2] = UInt8(128 | ((cp >> 6) & 63))
            output[pos + 3] = UInt8(128 | (cp & 63))
            pos += 4
        at = stop
    return TranscodeResult(at, pos, TranscodeStatus.complete)


def utf8_to_utf16[
    width: Int = 1
](
    data: ImmSpan[UInt8, _],
    output: MutSpan[UInt16, _],
    start: Int = 0,
    policy: UnicodePolicy = UnicodePolicy.strict,
) raises TextStreamError -> TranscodeResult:
    """Transcode a complete UTF-8 suffix into initialized UTF-16 storage.

    Validate start before writing. Stop on invalid input in strict mode.
    Replace maximal subparts with U+FFFD in replace mode. The nowide
    policy can also consume the offending continuation byte. Never split
    a pair or modify the unused suffix. Use 1, 2, 4, 8 or 16 ASCII lanes.
    O(1+consumed bytes) time and O(width) scratch. No retained references.
    """
    return _from_utf8[width, DType.uint16](data, output, start, policy)


def utf8_to_utf32[
    width: Int = 1
](
    data: ImmSpan[UInt8, _],
    output: MutSpan[UInt32, _],
    start: Int = 0,
    policy: UnicodePolicy = UnicodePolicy.strict,
) raises TextStreamError -> TranscodeResult:
    """Decode a UTF-8 suffix to scalar values using the utf8_to_utf16 policies.

    Store one unit per emitted scalar. Return the next absolute byte index.
    O(1+consumed bytes) work and O(width) scratch. No references escape.
    """
    return _from_utf8[width, DType.uint32](data, output, start, policy)


def utf16_to_utf8[
    width: Int = 1
](
    data: ImmSpan[UInt16, _],
    output: MutSpan[UInt8, _],
    start: Int = 0,
    policy: UnicodePolicy = UnicodePolicy.strict,
) raises TextStreamError -> TranscodeResult:
    """Encode UTF-16 to UTF-8 without splitting output scalars.

    In nowide mode a high surrogate consumes its attempted second unit.
    In replace mode isolated surrogates consume one unit. Strict mode
    stops before the first error. O(1+consumed units) time, O(width)
    scratch and no retained references.
    """
    return _to_utf8[width, DType.uint16](data, output, start, policy)


def utf32_to_utf8[
    width: Int = 1
](
    data: ImmSpan[UInt32, _],
    output: MutSpan[UInt8, _],
    start: Int = 0,
    policy: UnicodePolicy = UnicodePolicy.strict,
) raises TextStreamError -> TranscodeResult:
    """Encode UTF-32 to UTF-8, treating each invalid code unit separately.

    Strict mode stops before an invalid scalar. Both replacement policies
    emit one U+FFFD for it. Never split output scalars. O(1+consumed
    units) time and O(width) scratch. No retained references.
    """
    return _to_utf8[width, DType.uint32](data, output, start, policy)


struct UTF8Index(Copyable, Movable, Sized):
    """Own a validated UTF-8 snapshot and sampled scalar boundaries.

    For b bytes, n scalars, stride s>0, store b bytes and ceil(n/s)
    indices. Copies duplicate both arrays in linear work and space.
    Moves cost O(1). No public mutation.
    """

    var _data: List[UInt8]
    var _samples: List[Int]
    var _stride: Int
    var _count: Int

    def __init__(
        out self, data: ImmSpan[UInt8, _], stride: Int = 32
    ) raises TextStreamError:
        """Check stride then validate and own a copy. Empty has no samples.

        O(1+b) time and constant scratch besides the result. Invalid
        UTF-8 reports the same offsets as UTF8Validator. Retain no borrow.
        """
        if stride <= 0:
            raise TextStreamError.invalid_stride()
        var validator = UTF8Validator()
        validator.feed(data)
        validator.finish()
        var n = validator.scalar_count()
        var samples = 1 + (n - 1) // stride if n else 0
        if samples > Int.max // size_of[Int]():
            raise TextStreamError.offset_overflow()
        self._stride = stride
        self._count = n
        self._data = List[UInt8](capacity=len(data))
        self._samples = List[Int](capacity=samples)
        var skip = 0
        for i in range(len(data)):
            self._data.append(data[i])
            if (data[i] & 192) != 128:
                if not skip:
                    self._samples.append(i)
                    skip = stride
                skip -= 1

    def __len__(self) -> Int:
        """Number of Unicode scalars, in O(1)."""
        return self._count

    def sample_count(self) -> Int:
        """Number of stored offsets, in O(1)."""
        return len(self._samples)

    def bytes(self) -> ImmSpan[UInt8, origin_of(self._data[0])]:
        """Borrow all validated bytes in O(1), until ownership changes or ends.
        """
        return self._data[:]

    def byte_offset(self, index: Int) raises TextStreamError -> Int:
        """Locate the boundary before index, including n for the end.

        Require 0<=index<=n. Empty allows only zero. O(1+min(s,n))
        worst-case work and O(1) scratch. No mutation.
        """
        if index < 0 or index > self._count:
            raise TextStreamError.out_of_bounds()
        if index == self._count:
            return len(self._data)
        var pos = self._samples[index // self._stride]
        for _ in range(index % self._stride):
            pos += 1
            while (self._data[pos] & 192) == 128:
                pos += 1
        return pos

    def scalar(self, index: Int) raises TextStreamError -> UInt32:
        """Read code point at 0<=index<n, so empty always fails.

        O(1+min(s,n)) worst-case work, O(1) scratch. No borrow escapes.
        """
        if index == self._count:
            raise TextStreamError.out_of_bounds()
        var first = self.byte_offset(index)
        var (cp, _) = _read_utf8(self.bytes(), first)
        return UInt32(cp)


enum LineEnding(Equatable, ImplicitlyCopyable, Writable):
    """The exact terminator, or eof for the final unterminated record."""

    case lf
    case cr
    case crlf
    case eof


@fieldwise_init
struct LineRecord(Copyable, Movable):
    """Absolute first byte and raw content excluding the terminator.

    During delivery the reader owns the record. Copy in O(1+len(data))
    time and space to keep it. Moves of an owned record cost O(1).
    """

    var start: Int
    var data: List[UInt8]
    var ending: LineEnding


struct LineReader(Copyable, Movable):
    """Split arbitrary byte chunks at CR, LF or CRLF without decoding.

    Retain one reusable line buffer, O(1+longest line) space. A callback
    borrows the record for that call only. Reader copies duplicate the
    pending bytes independently. Moves take O(1). No input borrow escapes.
    """

    var _line: LineRecord
    var _at: Int
    var _cr: Bool
    var _closed: Bool

    def __init__(out self):
        """Begin at zero in O(1)."""
        self._line = LineRecord(0, List[UInt8](), LineEnding.eof)
        self._at = 0
        self._cr = False
        self._closed = False

    def __init__(out self, *, start: Int) raises TextStreamError:
        """Begin at a nonnegative absolute byte offset in O(1)."""
        if start < 0:
            raise TextStreamError.negative_offset()
        self = Self()
        self._at = start
        self._line.start = start

    def consumed(self) -> Int:
        """Absolute next byte offset including any pending CR. O(1)."""
        return self._at

    def reset(mut self):
        """Discard the buffer and reopen at zero in O(1). No delivery."""
        self = Self()

    def _deliver(mut self, ending: LineEnding, emit: Some[def(LineRecord)]):
        self._line.ending = ending
        emit(self._line)
        self._line.data.clear()
        self._line.start = self._at
        self._cr = False

    def feed(
        mut self, data: ImmSpan[UInt8, _], emit: Some[def(LineRecord)]
    ) raises TextStreamError:
        """Deliver each complete record. Empty chunks never resolve a CR.

        Reject closed state and then offset overflow before mutation or
        delivery. O(1+len(data)) amortized plus callbacks. A single call
        can also copy the pending line on growth.
        """
        if self._closed:
            raise TextStreamError.closed()
        if len(data) > Int.max - self._at:
            raise TextStreamError.offset_overflow()
        for c in data:
            if self._cr:
                if c == 10:
                    self._at += 1
                    self._deliver(LineEnding.crlf, emit)
                    continue
                self._deliver(LineEnding.cr, emit)
            self._at += 1
            if c == 13:
                self._cr = True
            elif c == 10:
                self._deliver(LineEnding.lf, emit)
            else:
                self._line.data.append(c)

    def finish(mut self, emit: Some[def(LineRecord)]) raises TextStreamError:
        """Resolve a pending CR and always deliver one final EOF record.

        Empty input and trailing breaks end with an empty record. Close
        until reset. Reject repeated calls. O(1) plus callback work.
        """
        if self._closed:
            raise TextStreamError.closed()
        self._closed = True
        if self._cr:
            self._deliver(LineEnding.cr, emit)
        self._deliver(LineEnding.eof, emit)
