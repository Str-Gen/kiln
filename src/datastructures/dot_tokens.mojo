"""Tokenize the DOT reader subset. See docs/read-graphviz.md."""

from std.collections import ImmSpan
from ._lane_search import _Hits
from .stable_partition import LanePredicate


union DOTError(Equatable, ImplicitlyCopyable, Writable):
    """Report source byte offsets or invalid DOT builder operations."""

    case syntax(Int)
    case unterminated_string(Int)
    case unterminated_comment(Int)
    case no_parent()
    case index(Int)
    case short_chain()
    case unrepresentable(Int)


enum DOTTokenKind(Equatable, ImplicitlyCopyable, Writable):
    """Quoted and numeric names are identifiers, never keywords."""

    case identifier
    case strict
    case graph
    case digraph
    case node
    case edge
    case subgraph
    case left_brace
    case right_brace
    case left_bracket
    case right_bracket
    case comma
    case semicolon
    case equal
    case arrow
    case dash
    case end
    case colon


@fieldwise_init
struct DOTToken(Copyable, Movable):
    """An owned DOT lexical value and half-open byte bounds."""

    var kind: DOTTokenKind
    var value: String
    var start: Int
    var end: Int


comptime _K = DOTTokenKind


def _skip(b: ImmSpan[UInt8, _], var i: Int) raises DOTError -> Int:
    var n = len(b)
    while i < n:
        var c = b[i]
        if c == 32 or 9 <= c <= 13:
            i += 1
        elif c == 35 or (c == 47 and i + 1 < n and b[i + 1] == 47):
            while i < n and b[i] != 10 and b[i] != 13:
                i += 1
        elif c == 47 and i + 1 < n and b[i + 1] == 42:
            var start = i
            i += 2
            while i < n - 1 and (b[i] != 42 or b[i + 1] != 47):
                i += 1
            if i >= n - 1:
                raise DOTError.unterminated_comment(start)
            i += 2
        else:
            break
    return i


def _name(c: UInt8) -> Bool:
    return c >= 128 or c == 95 or 97 <= (c | 32) <= 122


def _word(text: StringSpan) -> _K:
    var n = text.byte_length()
    if n < 4 or n > 8:
        return _K.identifier
    var first = text.as_bytes()[0] | 32
    if (
        first != 100
        and first != 101
        and first != 103
        and first != 110
        and first != 115
    ):
        return _K.identifier
    for c in text.as_bytes():
        if c >= 128:
            return _K.identifier
    var s = text.lower()
    if s == "node":
        return _K.node
    if s == "edge":
        return _K.edge
    if s == "graph":
        return _K.graph
    if s == "strict":
        return _K.strict
    if s == "digraph":
        return _K.digraph
    if s == "subgraph":
        return _K.subgraph
    return _K.identifier


@fieldwise_init
struct _QuoteHit(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, c: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return c.eq(34) | c.eq(92)


def _quoted[width: Int](s: StringSpan, start: Int) raises DOTError -> DOTToken:
    var b = s.as_bytes()
    var i = start
    var out = String()
    var hits = _Hits[width]()
    while True:
        var opening = i
        i += 1
        var piece = i
        while True:
            var j = hits.next(b, i, _QuoteHit())
            if j == len(b):
                raise DOTError.unterminated_string(opening)
            i = j + 1
            if b[j] == 34:
                out.write(s[byte=piece:j])
                break
            if i == len(b):
                raise DOTError.unterminated_string(opening)
            # Other pairs, including two backslashes, remain literal.
            if b[i] == 34 or b[i] == 10:
                out.write(s[byte=piece:j])
                if b[i] == 34:
                    out.write('"')
                piece = i + 1
            i += 1
        var plus = _skip(b, i)
        if plus == len(b) or b[plus] != 43:
            return {_K.identifier, out^, start, i}
        i = _skip(b, plus + 1)
        if i == len(b) or b[i] != 34:
            raise DOTError.syntax(i)


def _number(b: ImmSpan[UInt8, _], start: Int) raises DOTError -> Int:
    var i = start + Int(b[start] == 45)
    var begin = i
    while i < len(b) and 48 <= b[i] <= 57:
        i += 1
    var digits = i != begin
    if i < len(b) and b[i] == 46:
        i += 1
        begin = i
        while i < len(b) and 48 <= b[i] <= 57:
            i += 1
        digits |= i != begin
    if not digits:
        raise DOTError.syntax(start)
    return i


struct DOTLexer[o: ImmOrigin](Copyable, Movable):
    """Borrow UTF-8 input. Copies resume independently at the same offset."""

    var _source: StringSpan[Self.o]
    var _pos: Int

    def __init__(out self, text: StringSpan[Self.o]):
        """Begin at byte zero in O(1). Keep the source stationary."""
        self._source = text
        self._pos = 0

    def _pull[width: Int](self) raises DOTError -> DOTToken:
        var s = self._source
        var b = s.as_bytes()
        var n = len(b)
        var a = _skip(b, self._pos)
        if a == n:
            return {_K.end, String(), n, n}
        var c = b[a]
        var z = a + 1
        var kind = _K.identifier
        if _name(c):
            while z < n and (_name(b[z]) or 48 <= b[z] <= 57):
                z += 1
            kind = _word(s[byte=a:z])
        elif c == 34:
            return _quoted[width](s, a)
        elif c == 45 and z < n and (b[z] == 45 or b[z] == 62):
            kind = _K.dash if b[z] == 45 else _K.arrow
            z += 1
        elif c == 45 or c == 46 or 48 <= c <= 57:
            z = _number(b, a)
        elif c == 123:
            kind = _K.left_brace
        elif c == 125:
            kind = _K.right_brace
        elif c == 91:
            kind = _K.left_bracket
        elif c == 93:
            kind = _K.right_bracket
        elif c == 44:
            kind = _K.comma
        elif c == 59:
            kind = _K.semicolon
        elif c == 58:
            kind = _K.colon
        elif c == 61:
            kind = _K.equal
        else:
            raise DOTError.syntax(a)
        return {kind, String(s[byte=a:z]), a, z}

    def next[width: Int = 1](mut self) raises DOTError -> DOTToken:
        """Return the next owned token. Errors preserve the input position.

        O(1+examined bytes) time and O(width) scratch excluding the result.
        Use powers of two through 64. Empty input yields a stable end token.
        """
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid DOT width"
        var token = self._pull[width]()
        self._pos = token.end
        return token^
