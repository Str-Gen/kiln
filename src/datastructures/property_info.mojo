"""INFO streams over borrowed UTF-8. See docs/property-info.md."""

from ._lane_search import _Equals, _find_lane
from .property_tree import PropertyKind, PropertyTree
from .stable_partition import LanePredicate


union INFOError(Equatable, ImplicitlyCopyable, Writable):
    """Malformed INFO input with a zero-based byte offset."""

    case directive(Int)
    case nul(Int)
    case unterminated(Int)
    case after_continuation(Int)
    case unexpected_open(Int)
    case unexpected_close(Int)
    case missing_close(Int)
    case key_continuation(Int)
    case expected_fragment(Int)
    case bad_escape(Int)
    case invalid_limit()
    case byte_limit(Int)
    case depth_limit(Int)
    case node_limit(Int)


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


def _decode[width: Int](mut out: String, token: INFOToken[_]) raises INFOError:
    var text = token.raw
    var raw = text.as_bytes()
    var i = 0
    var letters = StringSpan("0abfnrtv\"'\\").as_bytes()
    var decoded = StringSpan("\0\x07\x08\x0c\n\r\t\x0b\"'\\")
    while i < len(raw):
        var slash = i + _find_lane[width, True](
            raw[i:], _Equals[DType.uint8](92)
        )
        out.write(text[byte=i:slash])
        if slash == len(raw):
            return
        var k = 0
        if slash + 1 == len(raw):
            raise INFOError.bad_escape(
                token.start + Int(token.kind == INFOTokenKind.quoted) + slash
            )
        while k < len(letters) and letters[k] != raw[slash + 1]:
            k += 1
        if k == len(letters):
            raise INFOError.bad_escape(
                token.start + Int(token.kind == INFOTokenKind.quoted) + slash
            )
        out.write(decoded[byte = k : k + 1])
        i = slash + 2


def read_property_info[
    width: Int = 1
](
    source: StringSpan,
    *,
    max_bytes: Int = 1048576,
    max_nodes: Int = 65536,
    max_depth: Int = 256,
) raises INFOError -> PropertyTree:
    """Parse an owned tree with automatic node kinds, preserving duplicates.

    Borrow input only for this call. Empty input gives just the root.
    Limits are nonnegative. Root is excluded from node count and at
    depth zero. Report malformed input or exceeded bounds without a
    partial result. For b bytes, expected O(1+b) work and space and
    worst-case O(1+b²) work under hash collisions. No recursion.
    """
    if max_bytes < 0 or max_nodes < 0 or max_depth < 0:
        raise INFOError.invalid_limit()
    if source.byte_length() > max_bytes:
        raise INFOError.byte_limit(max_bytes)
    var lexer = INFOLexer(source)
    var tree = PropertyTree()
    var parent = 0
    var depth = 0
    var last = -1
    var data_line = -1
    var continuing = False
    while True:
        var item = lexer.next[width]()
        if not item:
            break
        ref token = item.value()
        if continuing and token.kind != INFOTokenKind.quoted:
            raise INFOError.expected_fragment(token.start)
        if token.kind == INFOTokenKind.opening:
            if last < 0:
                raise INFOError.unexpected_open(token.start)
            parent = last
            depth += 1
            last = -1
            data_line = -1
        elif token.kind == INFOTokenKind.closing:
            if not parent:
                raise INFOError.unexpected_close(token.start)
            parent = tree._node(parent).parent
            depth -= 1
            last = -1
            data_line = -1
        elif continuing or token.line == data_line:
            # The last sibling owns the growing string across fragments.
            _decode[width](tree._node(last).value, token)
            continuing = token.continuation >= 0
            data_line = -1
        else:
            if token.continuation >= 0:
                raise INFOError.key_continuation(token.continuation)
            if depth >= max_depth:
                raise INFOError.depth_limit(token.start)
            if len(tree) - 1 >= max_nodes:
                raise INFOError.node_limit(token.start)
            var key = String()
            _decode[width](key, token)
            last = tree._append(parent, key^, String(), PropertyKind.automatic)
            data_line = token.line
    if continuing:
        raise INFOError.expected_fragment(source.byte_length())
    if parent:
        raise INFOError.missing_close(source.byte_length())
    return tree^
