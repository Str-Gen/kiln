"""Streaming record formats. See docs/record-formats.md."""

from std.collections import ImmSpan, MutSpan
from .stream_text import LineEnding, LineReader, LineRecord, TextStreamError
from .json import JSONError
from .json_tree import JSONDocument
from .json_serializer import JSONSerializer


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


union INIError(Equatable, ImplicitlyCopyable, Writable):
    """Configuration and total size errors or the one-based failing line."""

    case invalid_limit()
    case too_large()
    case line_limit(Int)
    case entry_limit(Int)
    case section_limit(Int)
    case duplicate_key(Int)
    case duplicate_section(Int)
    case syntax(Int)


struct _INIBuilder(Movable):
    var sections: Dict[String, Dict[String, String]]
    var root: Dict[String, String]
    var name: String
    var entries: Dict[String, String]
    var count: Int
    var number: Int

    def __init__(out self):
        self.sections = Dict[String, Dict[String, String]]()
        self.root = Dict[String, String]()
        self.name = String()
        self.entries = Dict[String, String]()
        self.count = 0
        self.number = 0

    def _save(mut self):
        if not self.name:
            swap(self.root, self.entries)
            return
        var previous = Dict[String, String]()
        swap(previous, self.entries)
        self.sections[self.name.copy()] = previous^

    def _add(
        mut self,
        source: StringSpan,
        line: LineRecord,
        max_line: Int,
        max_sections: Int,
        max_entries: Int,
    ) raises INIError:
        if line.ending == LineEnding.eof and not line.data:
            return
        self.number += 1
        if len(line.data) > max_line:
            raise INIError.line_limit(self.number)
        var stop = line.start + len(line.data)
        var trimmed = source[byte = line.start : stop].strip(" \t")
        if not trimmed or trimmed.startswith("#") or trimmed.startswith(";"):
            return
        if trimmed.startswith("["):
            if not trimmed.endswith("]"):
                raise INIError.syntax(self.number)
            var inside = trimmed[byte = 1 : trimmed.byte_length() - 1].strip(
                " \t"
            )
            if not inside or inside.find("[") or inside.find("]"):
                raise INIError.syntax(self.number)
            self._save()
            var name = String(inside)
            if name in self.sections or name in self.root:
                raise INIError.duplicate_section(self.number)
            if len(self.sections) >= max_sections:
                raise INIError.section_limit(self.number)
            self.name = name^
            return
        var delimiter = trimmed.find("=").or_else(-1)
        if delimiter <= 0:
            raise INIError.syntax(self.number)
        var key = String(trimmed[byte=:delimiter].strip(" \t"))
        if key in self.entries:
            raise INIError.duplicate_key(self.number)
        if self.count == max_entries:
            raise INIError.entry_limit(self.number)
        self.entries[key^] = String(
            trimmed[byte = delimiter + 1 :].strip(" \t")
        )
        self.count += 1


def parse_ini(
    source: StringSpan,
    *,
    max_bytes: Int = 1048576,
    max_line: Int = 65536,
    max_sections: Int = 1024,
    max_entries: Int = 65536,
) raises INIError -> Dict[String, Dict[String, String]]:
    """Parse bounded, case-sensitive INI into owned section dictionaries.

    The empty name always holds the root, even for empty input. Retain
    empty named sections. Strip spaces and tabs. Ignore whole-line # and
    semicolon comments. Split at the first equals sign with no escapes.
    Reject duplicate keys, section names and section/root-key collisions.
    Check nonnegative limits, total input bytes, then physical lines in
    order. Line limits exclude breaks. All keys count toward max_entries.
    No partial publication, mutation or retained input views. For b bytes
    use O(1+b) expected time and storage, O(1+b²) under hash collisions.
    """
    if min(max_bytes, max_line, max_sections, max_entries) < 0:
        raise INIError.invalid_limit()
    if source.byte_length() > max_bytes:
        raise INIError.too_large()
    var builder = _INIBuilder()
    var failure = Optional[INIError]()

    def visit(
        line: LineRecord,
    ) {mut failure, mut builder, source, max_line, max_sections, max_entries}:
        if not failure:
            try:
                builder._add(source, line, max_line, max_sections, max_entries)
            except err:
                failure = err

    var reader = LineReader()
    try:
        reader.feed(source.as_bytes(), visit)
        reader.finish(visit)
    except:
        raise INIError.too_large()
    if failure:
        raise failure.value()
    builder._save()
    var root = Dict[String, String]()
    swap(root, builder.root)
    var result = Dict[String, Dict[String, String]]()
    swap(result, builder.sections)
    result[""] = root^
    return result^


@fieldwise_init
struct JSONLine(Copyable, Movable):
    """One-based number, absolute start, LF flag and one parse outcome.

    Exactly one optional is populated by the reader. JSONError offsets
    are relative to start. Deep copies own their documents, O(1+record
    bytes) work and storage. Moves cost O(1).
    """

    var number: Int
    var start: Int
    var terminated: Bool
    var document: Optional[JSONDocument]
    var failure: Optional[JSONError]


struct _JSONLineState(Movable):
    var number: Int
    var start: Int
    var limit: Int
    var pending: List[UInt8]

    def __init__(out self, depth: Int):
        self.number = 0
        self.start = 0
        self.limit = depth
        self.pending = List[UInt8]()

    def _line(mut self, line: LineRecord, emit: Some[def(JSONLine)]):
        # A lone CR is still part of this JSON record. Only LF separates.
        self.pending.extend(line.data[:])
        if line.ending == LineEnding.cr:
            self.pending.append(13)
            return
        var terminated = line.ending != LineEnding.eof
        if not terminated and not self.pending:
            return
        self.number += 1
        var doc = Optional[JSONDocument]()
        var error = Optional[JSONError]()
        try:
            doc = JSONDocument(self.pending[:], max_depth=self.limit)
        except err:
            error = err
        emit(JSONLine(self.number, self.start, terminated, doc^, error^))
        self.start = line.start + len(line.data) + _break_size(line.ending)
        self.pending.clear()


def _json_lines[
    finish: Bool
](
    mut lines: LineReader,
    mut state: _JSONLineState,
    chunk: ImmSpan[UInt8, _],
    emit: Some[def(JSONLine)],
) raises JSONError:
    def visit(line: LineRecord) {mut state, emit}:
        state._line(line, emit)

    try:
        comptime if finish:
            lines.finish(visit)
        else:
            lines.feed(chunk, visit)
    except err:
        if err == TextStreamError.closed():
            raise JSONError.closed()
        raise JSONError.offset_overflow()


struct JSONLinesReader(Movable):
    """Strict LF or CRLF records with independent parsing and recovery.

    Each callback borrows a result for the call only. No chunk retained.
    O(1+largest record) storage. O(1+n+c) expected time on n bytes
    and c calls, O(1+n²+c) with hash collisions, plus callbacks.
    """

    var _lines: LineReader
    var _state: _JSONLineState

    def __init__(out self, max_depth: Int = 128) raises JSONError:
        """Open at zero. Reject negative depth, allow scalars at zero. O(1)."""
        if max_depth < 0:
            raise JSONError.invalid_depth()
        self._lines = LineReader()
        self._state = _JSONLineState(max_depth)

    def reset(mut self):
        """Discard incomplete input, retain depth limit and reopen in O(1)."""
        var depth = self._state.limit
        self._lines.reset()
        self._state = _JSONLineState(depth)

    def feed(
        mut self, chunk: ImmSpan[UInt8, _], emit: Some[def(JSONLine)]
    ) raises JSONError:
        """Emit LF-terminated records, even blank ones, in source order.

        An empty chunk does nothing. Closed and offset overflow errors
        precede mutation. One chunk may complete a long pending record.
        Invalid documents emit a failure and parsing resumes at the next
        line. Reject duplicate keys. Preserve valid number spellings.
        """
        _json_lines[False](self._lines, self._state, chunk, emit)

    def finish(mut self, emit: Some[def(JSONLine)]) raises JSONError:
        """Emit a nonempty unterminated tail, then close until reset.

        No phantom record on empty input or after LF. Reject repeated
        finish. Expected O(1+pending bytes), plus consumer work.
        """
        _json_lines[True](
            self._lines, self._state, StringSpan("").as_bytes(), emit
        )


struct JSONLineWriter[origin: ImmOrigin](Movable):
    """Serialize a borrowed document as compact JSON followed by one LF.

    The document must outlive the writer. No destination borrow escapes.
    O(1+depth) scratch, O(1) moves.
    """

    var _body: JSONSerializer[Self.origin]
    var _done: Bool

    def __init__(out self, ref[Self.origin] doc: JSONDocument):
        """Start a record at the root in O(1)."""
        self._body = JSONSerializer(doc)
        self._done = False

    def done(self) -> Bool:
        """True only after writing LF. O(1)."""
        return self._done

    def reset(mut self):
        """Restart the borrowed document in O(1+depth)."""
        self._body.reset()
        self._done = False

    def write(mut self, destination: MutSpan[UInt8, _]) -> Int:
        """Write up to capacity. Return bytes written and preserve the suffix.

        Empty sinks or completed records do nothing. O(1+written) amortized
        for a complete pass, including the final LF.
        """
        if self._done:
            return 0
        var n = self._body.write(destination)
        if n < len(destination):
            destination[n] = 10
            self._done = True
            return n + 1
        return n
