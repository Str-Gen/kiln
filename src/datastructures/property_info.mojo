"""INFO streams over borrowed UTF-8. See docs/property-info.md."""

from ._lane_search import _find_lane
from .stable_partition import LanePredicate


union INFOError(Equatable, ImplicitlyCopyable, Writable):
    """Malformed INFO input with a zero-based byte offset."""

    case directive(Int)
    case nul(Int)
    case unterminated(Int)
    case after_continuation(Int)


enum INFOTokenKind(Equatable, ImplicitlyCopyable, Writable):
    """Braces at token start are distinct from literal word contents."""

    case opening
    case closing
    case word
    case quoted


@fieldwise_init
struct INFOToken[o: ImmOrigin](ImplicitlyCopyable):
    """A token borrowing its source, independent of the lexer. O(1) copy.

    Half-open byte offsets include surrounding quotes. Raw text omits
    them. Line starts at one. Continuation is the backslash index or −1.
    """

    var kind: INFOTokenKind
    var raw: StringSpan[Self.o]
    var start: Int
    var end: Int
    var line: Int
    var continuation: Int


enum _Run(Equatable, ImplicitlyCopyable):
    case word
    case comment
    case quoted


@fieldwise_init
struct _Delimiter[run: _Run](LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, c: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        comptime if Self.run == _Run.word:
            return c.eq(0) | c.eq(32) | c.eq(59) | (c.ge(9) & c.le(13))
        elif Self.run == _Run.quoted:
            return c.eq(0) | c.eq(10) | c.eq(34) | c.eq(92)
        else:
            return c.eq(0) | c.eq(10)


def _space(c: UInt8) -> Bool:
    return c == 32 or (9 <= c and c <= 13)


struct INFOLexer[o: ImmOrigin](Copyable, Movable):
    """Allocation-free lexer. Copies borrow the same text independently."""

    var _source: StringSpan[Self.o]
    var _pos: Int
    var _line: Int
    var _leading: Bool

    def __init__(out self, source: StringSpan[Self.o]):
        """Borrow the full source until the last token or cursor dies. O(1)."""
        self._source = source
        self._pos = 0
        self._line = 1
        self._leading = True

    def next[
        width: Int = 1
    ](mut self) raises INFOError -> Optional[INFOToken[Self.o]]:
        """Pull one raw token or return None on empty or exhausted input.

        Reject line-leading directives, raw NUL, unterminated quotes
        and malformed continuation tails without advancing on error.
        O(1+bytes inspected) per pull at fixed width and O(width) scratch.
        """
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid INFO width"
        var source = self._source
        var raw = source.as_bytes()
        var n = len(raw)
        var i = self._pos
        var line = self._line
        var leading = self._leading
        # Keep all state local until this pull has succeeded.
        while i < n:
            if _space(raw[i]):
                if raw[i] == 10:
                    line += 1
                    leading = True
                i += 1
            elif raw[i] == 59:
                i += _find_lane[width, True](
                    raw[i:], _Delimiter[_Run.comment]()
                )
            else:
                break
        if i == n:
            self._pos = i
            return None
        if raw[i] == 0:
            raise INFOError.nul(i)
        if leading and raw[i] == 35:
            raise INFOError.directive(i)
        var start = i
        var continuation = -1
        var kind = INFOTokenKind.word
        if raw[i] == 123:
            kind = INFOTokenKind.opening
            i += 1
        elif raw[i] == 125:
            kind = INFOTokenKind.closing
            i += 1
        elif raw[i] == 34:
            kind = INFOTokenKind.quoted
            i += 1
            while True:
                i += _find_lane[width, True](raw[i:], _Delimiter[_Run.quoted]())
                if i == n or raw[i] == 10:
                    raise INFOError.unterminated(i)
                if raw[i] == 0:
                    raise INFOError.nul(i)
                i += 1
                if raw[i - 1] == 34:
                    break
                # Escaped quote or slash. Decoding validates the alphabet.
                if i == n or raw[i] == 10:
                    raise INFOError.unterminated(i)
                if raw[i] == 0:
                    raise INFOError.nul(i)
                i += 1
        else:
            i += _find_lane[width, True](raw[i:], _Delimiter[_Run.word]())
        var end = i
        var trim = Int(kind == INFOTokenKind.quoted)
        if trim:
            while i < n and raw[i] != 10 and _space(raw[i]):
                i += 1
            if i < n and raw[i] == 92:
                continuation = i
                i += 1
                while i < n and raw[i] != 10 and _space(raw[i]):
                    i += 1
                if i < n and raw[i] != 10 and raw[i] != 59:
                    if raw[i] == 0:
                        raise INFOError.nul(i)
                    raise INFOError.after_continuation(i)
        self._pos = i
        self._line = line
        self._leading = False
        return INFOToken(
            kind,
            source[byte = start + trim : end - trim],
            start,
            end,
            line,
            continuation,
        )
