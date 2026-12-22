"""Streaming record formats. See docs/record-formats.md."""

from std.collections import ImmSpan, MutSpan
from .stream_text import LineEnding, LineReader, LineRecord


union CSVError(Equatable, ImplicitlyCopyable, Writable):
    """Absolute byte offsets for bad quotes and unterminated input at EOF."""

    case bad_quote(Int)
    case after_quote(Int)
    case unterminated(Int)
    case offset_overflow()
    case closed()
    case empty_row()


@fieldwise_init
struct CSVField(Copyable, Movable):
    """Original field start (including an opening quote) and decoded bytes.

    Copies own their bytes in O(1+length) work and space. Moves cost O(1).
    """

    var start: Int
    var data: List[UInt8]


@fieldwise_init
struct CSVRow(Copyable, Movable):
    """Record start, ordered fields and exact final break, or eof.

    Copy to keep beyond delivery. Deep copies take O(1+fields+bytes)
    work and space. Moves cost O(1).
    """

    var start: Int
    var fields: List[CSVField]
    var ending: LineEnding


enum _CSVMode(Equatable, ImplicitlyCopyable):
    case initial
    case plain
    case quoted
    case closing


def _break_size(ending: LineEnding) -> Int:
    if ending == LineEnding.eof:
        return 0
    return 2 if ending == LineEnding.crlf else 1


struct _CSVState(Movable):
    var row: CSVRow
    var field: CSVField
    var mode: _CSVMode

    def __init__(out self):
        self.row = CSVRow(0, List[CSVField](), LineEnding.eof)
        self.field = CSVField(0, List[UInt8]())
        self.mode = _CSVMode.initial

    def _push(mut self, next_start: Int):
        var value = CSVField(next_start, List[UInt8]())
        swap(value, self.field)
        self.row.fields.append(value^)
        self.mode = _CSVMode.initial

    def _line(
        mut self, line: LineRecord, emit: Some[def(CSVRow)]
    ) raises CSVError:
        for i in range(len(line.data)):
            var c = line.data[i]
            if self.mode == _CSVMode.quoted:
                if c == 34:
                    self.mode = _CSVMode.closing
                else:
                    self.field.data.append(c)
            elif c == 44:
                self._push(line.start + i + 1)
            elif self.mode == _CSVMode.closing:
                if c != 34:
                    raise CSVError.after_quote(line.start + i)
                self.field.data.append(c)
                self.mode = _CSVMode.quoted
            elif c == 34:
                if self.mode != _CSVMode.initial:
                    raise CSVError.bad_quote(line.start + i)
                self.mode = _CSVMode.quoted
            else:
                self.mode = _CSVMode.plain
                self.field.data.append(c)
        var at = line.start + len(line.data)
        if self.mode == _CSVMode.quoted:
            if line.ending == LineEnding.eof:
                raise CSVError.unterminated(at)
            if line.ending != LineEnding.lf:
                self.field.data.append(13)
            if line.ending != LineEnding.cr:
                self.field.data.append(10)
            return
        if line.ending == LineEnding.eof and self.row.start == at:
            return
        var next_start = at + _break_size(line.ending)
        self._push(next_start)
        self.row.ending = line.ending
        emit(self.row)
        self.row.fields.clear()
        self.row.start = next_start


def _csv_read[
    finish: Bool
](
    mut lines: LineReader,
    mut state: _CSVState,
    chunk: ImmSpan[UInt8, _],
    emit: Some[def(CSVRow)],
) raises CSVError:
    var failure = Optional[CSVError]()

    def visit(line: LineRecord) {mut failure, mut state, emit}:
        if not failure:
            try:
                state._line(line, emit)
            except err:
                failure = err

    try:
        comptime if finish:
            lines.finish(visit)
        else:
            lines.feed(chunk, visit)
    except:
        raise CSVError.offset_overflow()
    if failure:
        raise failure.value()


struct CSVReader(Movable):
    """Incremental comma-separated bytes with doubled quotes and raw newlines.

    Delivery is synchronous. Borrow rows only during the callback. No
    input borrow escapes. Retain O(1+largest record) bytes and descriptors.
    For n bytes over c feeds use O(1+n+c) total time plus callbacks.
    A physical line is parsed when its terminator is known or at EOF.
    """

    var _lines: LineReader
    var _state: _CSVState
    var _closed: Bool

    def __init__(out self):
        """Open an empty reader at byte zero in O(1)."""
        self._lines = LineReader()
        self._state = _CSVState()
        self._closed = False

    def reset(mut self):
        """Discard partial data and reopen at zero. O(1+pending fields)."""
        self = Self()

    def feed(
        mut self, chunk: ImmSpan[UInt8, _], emit: Some[def(CSVRow)]
    ) raises CSVError:
        """Consume any chunk, including empty. Deliver only complete rows.

        On error close and keep all earlier deliveries. One feed may
        process an entire pending line. Any further calls require reset.
        """
        if self._closed:
            raise CSVError.closed()
        self._closed = True
        _csv_read[False](self._lines, self._state, chunk, emit)
        self._closed = False

    def finish(mut self, emit: Some[def(CSVRow)]) raises CSVError:
        """Resolve a pending break and any last row, then close.

        Empty input and a terminal break add no extra row. A blank line
        has one empty field. O(1+pending record bytes) plus callbacks.
        """
        if self._closed:
            raise CSVError.closed()
        self._closed = True
        _csv_read[True](
            self._lines, self._state, StringSpan("").as_bytes(), emit
        )


enum _CSVStage(Equatable, ImplicitlyCopyable):
    case begin
    case body
    case doubled
    case separator
    case lf
    case done


struct CSVWriter[origin: ImmOrigin](Movable):
    """Emit one borrowed nonempty field sequence with a CRLF terminator.

    Ignore source offsets. Quote exactly fields containing comma, quote,
    CR or LF. Double each quote. Empty fields have no payload or quotes.
    The input must outlive the writer. Constant state and O(1) moves.
    """

    var _fields: ImmSpan[CSVField, Self.origin]
    var _field: Int
    var _at: Int
    var _quoted: Bool
    var _stage: _CSVStage

    def __init__(
        out self, fields: ImmSpan[CSVField, Self.origin]
    ) raises CSVError:
        """Reject zero fields in O(1). Use one empty field for a blank line."""
        if not fields:
            raise CSVError.empty_row()
        self._fields = fields
        self._field = 0
        self._at = 0
        self._quoted = False
        self._stage = _CSVStage.begin

    def done(self) -> Bool:
        """True once LF has been written. O(1)."""
        return self._stage == _CSVStage.done

    def reset(mut self):
        """Restart the same row without changing its storage. O(1)."""
        self._field = 0
        self._at = 0
        self._quoted = False
        self._stage = _CSVStage.begin

    def _next(mut self) -> UInt8:
        if self._stage == _CSVStage.lf:
            self._stage = _CSVStage.done
            return 10
        if self._stage == _CSVStage.doubled:
            self._stage = _CSVStage.body
            return 34
        if self._stage == _CSVStage.begin:
            self._stage = _CSVStage.body
            self._at = 0
            self._quoted = False
            for c in self._fields[self._field].data:
                if c == 34 or c == 44 or c == 10 or c == 13:
                    self._quoted = True
                    return 34
        if self._stage == _CSVStage.body:
            ref data = self._fields[self._field].data
            if self._at < len(data):
                var c = data[self._at]
                self._at += 1
                if c == 34:
                    self._stage = _CSVStage.doubled
                return c
            self._stage = _CSVStage.separator
            if self._quoted:
                return 34
        self._field += 1
        if self._field == len(self._fields):
            self._stage = _CSVStage.lf
            return 13
        self._stage = _CSVStage.begin
        return 44

    def write(mut self, destination: MutSpan[UInt8, _]) -> Int:
        """Fill a disjoint sink through the last LF. Return bytes written.

        Empty sinks and completed rows do nothing. Preserve the unwritten
        suffix. Retain no output reference. For b output bytes in c calls
        take O(b+c) time over a complete pass. Starting a field can scan
        its entire payload to decide quoting.
        """
        var k = 0
        while k < len(destination) and not self.done():
            destination[k] = self._next()
            k += 1
        return k
