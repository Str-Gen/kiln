"""Streaming JSON syntax and token offsets. See docs/json.md."""

from std.collections import ImmSpan


union JSONError(Equatable, ImplicitlyCopyable, Writable):
    """Absolute byte offsets. End-of-input uses the length of the stream."""

    case invalid_depth()
    case depth_limit(Int)
    case syntax(Int)
    case extra_data(Int)
    case invalid_number(Int)
    case invalid_utf8(Int)
    case invalid_escape(Int)
    case unexpected_end(Int)
    case offset_overflow()
    case closed()
    case duplicate_key(Int)
    case number_range(Int)


enum JSONTokenKind(Equatable, ImplicitlyCopyable, Writable):
    """JSON punctuation and primitive tokens. Keys are distinct from values."""

    case object_start
    case object_end
    case array_start
    case array_end
    case comma
    case colon
    case key
    case string
    case number
    case true_value
    case false_value
    case null_value


@fieldwise_init
struct JSONToken(Equatable, ImplicitlyCopyable, Writable):
    """One complete token in [start,end), including any quotes, no trivia.

    Offsets are relative to the document start. No input bytes are retained.
    O(1) value construction, copy, comparison and writing at fixed Int width.
    """

    var kind: JSONTokenKind
    var start: Int
    var end: Int

    def __eq__(self, other: Self) -> Bool:
        """Compare kind and both offsets."""
        return (
            self.kind == other.kind
            and self.start == other.start
            and self.end == other.end
        )

    def write_to(self, mut writer: Some[Writer]):
        """Write the kind and half-open byte interval for diagnostics."""
        writer.write(self.kind, " [", self.start, ", ", self.end, ")")


enum _Next(Equatable, ImplicitlyCopyable):
    case root
    case complete
    case first_element
    case element
    case after_element
    case first_key
    case key
    case colon
    case member
    case after_member


enum _Lex(Equatable, ImplicitlyCopyable):
    case normal
    case quoted
    case escape
    case unicode
    case low_slash
    case low_u
    case low_digits
    case word_true
    case word_false
    case word_null


enum _Number(Equatable, ImplicitlyCopyable):
    case inactive
    case minus
    case zero
    case integer
    case point
    case fraction
    case exponent
    case sign
    case exponent_digits


def _discard(token: JSONToken):
    _ = token


def _digit(c: UInt8) -> Bool:
    return c >= 48 and c <= 57


def _hex(c: UInt8) -> Int:
    if _digit(c):
        return Int(c) - 48
    var lower = c | 32
    if 97 <= lower and lower <= 102:
        return Int(lower) - 87
    return -1


struct JSONValidator(Movable):
    """Validate one strict UTF-8 JSON document across borrowed byte chunks.

    No comments, trailing commas, unpaired surrogates, BOM or nonfinite
    extensions. Numbers are grammatical tokens with no conversion or
    length limit beyond Int. Duplicate keys are syntactically valid.
    Use finish even for empty input. An error closes this document.
    Total O(n+c) work for n bytes in c feeds, O(d+1) scratch for peak
    container depth d, excluding callback work. No recursion or retained
    chunk views. Moving the state takes O(1).
    """

    var _limit: Int
    var _parents: List[_Next]
    var _next: _Next
    var _mode: _Lex
    var _number: _Number
    var _offset: Int
    var _start: Int
    var _remaining: Int
    var _min_byte: UInt8
    var _max_byte: UInt8
    var _unit: Int
    var _closed: Bool

    def __init__(out self, max_depth: Int = 128) raises JSONError:
        """Start in O(1). Reject negative limits. Zero permits scalars only."""
        if max_depth < 0:
            raise JSONError.invalid_depth()
        self._limit = max_depth
        self._parents = List[_Next]()
        self._next = _Next.root
        self._mode = _Lex.normal
        self._number = _Number.inactive
        self._offset = 0
        self._start = 0
        self._remaining = 0
        self._min_byte = 128
        self._max_byte = 191
        self._unit = 0
        self._closed = False

    def consumed(self) -> Int:
        """Return the number of accepted bytes so far in O(1)."""
        return self._offset

    def reset(mut self):
        """Discard the document in O(d+1), retaining stack capacity and limit.
        """
        self._parents.clear()
        self._next = _Next.root
        self._mode = _Lex.normal
        self._number = _Number.inactive
        self._offset = 0
        self._start = 0
        self._remaining = 0
        self._closed = False

    def _number_byte(mut self, c: UInt8) raises JSONError -> Bool:
        """Consume a number byte or return False to rescan a delimiter once."""
        var state = self._number
        if _digit(c):
            if state == _Number.zero:
                raise JSONError.invalid_number(self._offset)
            if state == _Number.minus:
                self._number = _Number.zero if c == 48 else _Number.integer
            elif state == _Number.point:
                self._number = _Number.fraction
            elif state == _Number.exponent or state == _Number.sign:
                self._number = _Number.exponent_digits
            return True
        if state == _Number.exponent and (c == 43 or c == 45):
            self._number = _Number.sign
            return True
        if not self._ends_number():
            raise JSONError.invalid_number(self._offset)
        if c == 46 and (state == _Number.zero or state == _Number.integer):
            self._number = _Number.point
            return True
        if (c == 69 or c == 101) and state != _Number.exponent_digits:
            self._number = _Number.exponent
            return True
        return False

    def _ends_number(self) -> Bool:
        return (
            self._number == _Number.zero
            or self._number == _Number.integer
            or self._number == _Number.fraction
            or self._number == _Number.exponent_digits
        )

    def _utf8(mut self, c: UInt8) raises JSONError:
        # Restrict the first continuation to rule out overlong encodings,
        # encoded surrogates and scalar values above U+10FFFF.
        if self._remaining:
            if c < self._min_byte or c > self._max_byte:
                raise JSONError.invalid_utf8(self._offset)
            self._remaining -= 1
            self._min_byte = 128
            self._max_byte = 191
            return
        if c < 194 or c > 244:
            raise JSONError.invalid_utf8(self._offset)
        self._remaining = 1 if c < 224 else (2 if c < 240 else 3)
        self._min_byte = UInt8(160 if c == 224 else (144 if c == 240 else 128))
        self._max_byte = UInt8(159 if c == 237 else (143 if c == 244 else 191))

    def _escape(mut self, c: UInt8) raises JSONError:
        if self._mode == _Lex.escape:
            if c == 117:
                self._mode = _Lex.unicode
                self._remaining = 4
                self._unit = 0
            elif (
                c == 34
                or c == 92
                or c == 47
                or c == 98
                or c == 102
                or c == 110
                or c == 114
                or c == 116
            ):
                self._mode = _Lex.quoted
            else:
                raise JSONError.invalid_escape(self._offset)
        elif self._mode == _Lex.low_slash:
            if c != 92:
                raise JSONError.invalid_escape(self._offset)
            self._mode = _Lex.low_u
        elif self._mode == _Lex.low_u:
            if c != 117:
                raise JSONError.invalid_escape(self._offset)
            self._mode = _Lex.low_digits
            self._remaining = 4
            self._unit = 0
        else:
            var h = _hex(c)
            if h < 0:
                raise JSONError.invalid_escape(self._offset)
            self._unit = self._unit * 16 + h
            self._remaining -= 1
            if self._remaining:
                return
            var low = self._unit >= 0xDC00 and self._unit <= 0xDFFF
            if low != (self._mode == _Lex.low_digits):
                raise JSONError.invalid_escape(self._offset)
            if self._unit >= 0xD800 and self._unit <= 0xDBFF:
                self._mode = _Lex.low_slash
            else:
                self._mode = _Lex.quoted

    def _word(
        mut self,
        c: UInt8,
        text: StringSpan,
        kind: JSONTokenKind,
        emit: Some[def(JSONToken)],
    ) raises JSONError:
        var index = self._offset - self._start
        if c != text.as_bytes()[index]:
            raise JSONError.syntax(self._offset)
        if index + 1 == text.byte_length():
            self._mode = _Lex.normal
            emit(JSONToken(kind, self._start, self._offset + 1))

    def _normal(
        mut self, c: UInt8, emit: Some[def(JSONToken)]
    ) raises JSONError:
        if c == 32 or c == 9 or c == 10 or c == 13:
            return
        var state = self._next
        var pos = self._offset
        comptime K = JSONTokenKind
        if state == _Next.complete:
            raise JSONError.extra_data(pos)
        if c == 93 and (
            state == _Next.first_element or state == _Next.after_element
        ):
            self._next = self._parents.pop()
            emit(JSONToken(K.array_end, pos, pos + 1))
        elif c == 125 and (
            state == _Next.first_key or state == _Next.after_member
        ):
            self._next = self._parents.pop()
            emit(JSONToken(K.object_end, pos, pos + 1))
        elif state == _Next.after_element or state == _Next.after_member:
            if c != 44:
                raise JSONError.syntax(pos)
            self._next = (
                _Next.element if state == _Next.after_element else _Next.key
            )
            emit(JSONToken(K.comma, pos, pos + 1))
        elif state == _Next.colon:
            if c != 58:
                raise JSONError.syntax(pos)
            self._next = _Next.member
            emit(JSONToken(K.colon, pos, pos + 1))
        elif state == _Next.first_key or state == _Next.key:
            if c != 34:
                raise JSONError.syntax(pos)
            self._start = pos
            self._mode = _Lex.quoted
            self._next = _Next.colon
        else:
            # Here a value is mandatory. Store its continuation before
            # entering a nested container or consuming the primitive.
            var after = _Next.complete if state == _Next.root else (
                _Next.after_member if state
                == _Next.member else _Next.after_element
            )
            self._start = pos
            if c == 91 or c == 123:
                if len(self._parents) >= self._limit:
                    raise JSONError.depth_limit(pos)
                self._parents.append(after)
                self._next = _Next.first_element if c == 91 else _Next.first_key
                emit(
                    JSONToken(
                        K.array_start if c == 91 else K.object_start,
                        pos,
                        pos + 1,
                    )
                )
                return
            self._next = after
            if c == 34:
                self._mode = _Lex.quoted
            elif c == 116:
                self._mode = _Lex.word_true
            elif c == 102:
                self._mode = _Lex.word_false
            elif c == 110:
                self._mode = _Lex.word_null
            elif c == 45:
                self._number = _Number.minus
            elif _digit(c):
                self._number = _Number.zero if c == 48 else _Number.integer
            else:
                raise JSONError.syntax(pos)

    def _step(mut self, c: UInt8, emit: Some[def(JSONToken)]) raises JSONError:
        comptime K = JSONTokenKind
        if self._number != _Number.inactive:
            if self._number_byte(c):
                return
            self._number = _Number.inactive
            emit(JSONToken(K.number, self._start, self._offset))
        if self._mode == _Lex.normal:
            self._normal(c, emit)
        elif self._mode == _Lex.quoted:
            if self._remaining or c >= 128:
                self._utf8(c)
            elif c == 34:
                var kind = K.key if self._next == _Next.colon else K.string
                self._mode = _Lex.normal
                emit(JSONToken(kind, self._start, self._offset + 1))
            elif c == 92:
                self._mode = _Lex.escape
            elif c < 32:
                raise JSONError.syntax(self._offset)
        elif self._mode == _Lex.word_true:
            self._word(c, "true", K.true_value, emit)
        elif self._mode == _Lex.word_false:
            self._word(c, "false", K.false_value, emit)
        elif self._mode == _Lex.word_null:
            self._word(c, "null", K.null_value, emit)
        else:
            self._escape(c)

    def feed(
        mut self, chunk: ImmSpan[UInt8, _], emit: Some[def(JSONToken)]
    ) raises JSONError:
        """Borrow a chunk and emit completed tokens in document order.

        An empty chunk does nothing on a live stream. Completed tokens already
        delivered survive later errors. The offending byte is not consumed.
        O(n+1) amortized work for n bytes plus callbacks. Reject a closed
        stream or Int offset overflow before processing any bytes.
        """
        if self._closed:
            raise JSONError.closed()
        self._closed = True
        if len(chunk) > Int.max - self._offset:
            raise JSONError.offset_overflow()
        for c in chunk:
            self._step(c, emit)
            self._offset += 1
        self._closed = False

    def feed(mut self, chunk: ImmSpan[UInt8, _]) raises JSONError:
        """Validate as in feed(chunk, emit), discarding emitted tokens."""
        self.feed(chunk, _discard)

    def finish(mut self, emit: Some[def(JSONToken)]) raises JSONError:
        """Close once and emit any final number. O(1) plus callback work.

        Empty or incomplete input raises unexpected_end at the stream length.
        Reset before any further calls to feed or finish.
        """
        if self._closed:
            raise JSONError.closed()
        self._closed = True
        if self._ends_number():
            emit(JSONToken(JSONTokenKind.number, self._start, self._offset))
            self._number = _Number.inactive
        if (
            self._mode != _Lex.normal
            or self._number != _Number.inactive
            or self._next != _Next.complete
        ):
            raise JSONError.unexpected_end(self._offset)

    def finish(mut self) raises JSONError:
        """Close and check completeness as in finish(emit), discarding tokens.
        """
        self.finish(_discard)


def validate_json(
    data: ImmSpan[UInt8, _], max_depth: Int = 128
) raises JSONError:
    """Validate one document without retaining bytes. See JSONValidator.

    O(n+1) time and O(d+1) space at peak depth d. Empty input fails.
    """
    var validator = JSONValidator(max_depth)
    validator.feed(data)
    validator.finish()


def json_tokens(
    data: ImmSpan[UInt8, _], max_depth: Int = 128
) raises JSONError -> List[JSONToken]:
    """Return all token intervals for one complete document, or raise.

    Borrow input without mutation. Same rules as validate_json. O(n+1)
    time and O(t+d+1) space for t tokens at peak depth d. Empty input fails.
    """
    var tokens = List[JSONToken]()

    def collect(token: JSONToken) {mut tokens}:
        tokens.append(token)

    var validator = JSONValidator(max_depth)
    validator.feed(data, collect)
    validator.finish(collect)
    return tokens^
