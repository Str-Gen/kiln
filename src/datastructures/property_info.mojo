"""INFO streams over borrowed UTF-8. See docs/property-info.md."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from ._lane_mask import _lane_mask
from ._lane_search import _Equals, _find_lane
from .property_tree import PropertyKind, PropertyTree
from .stable_partition import LanePredicate


union INFOError(Equatable, ImplicitlyCopyable, Writable):
    """Format or limit error. Input positions are zero-based byte offsets."""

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
    case output_limit()
    case root_value()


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

    def _append[width: Int](self, mut out: String) raises INFOError:
        _expand[width](
            out, self.raw, self.start + Int(self.kind == INFOTokenKind.quoted)
        )

    def decoded[width: Int = 1](self) raises INFOError -> String:
        """Decode one lexer token, reporting a bad slash at its source offset.

        Use only tokens as returned. Preserve empty fields. Return
        independently owned text in O(1+bytes) time and space.
        """
        var out = String()
        self._append[width](out)
        return out^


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


struct _Hits[width: Int](Movable):
    # Scans monotonically with the same predicate and byte span.
    # Retain other hits from a group when the first one was consumed.
    var after: Int
    var pending: UInt64

    def __init__(out self):
        self.after = 0
        self.pending = 0

    @inline(.always)
    def next[
        P: LanePredicate
    ](mut self, data: ImmSpan[UInt8, _], start: Int, test: P) -> Int:
        comptime assert P.dtype == DType.uint8
        var i = start
        comptime if Self.width > 1:
            var src = data.unsafe_ptr()
            while True:
                while self.pending:
                    var pos = (
                        self.after
                        - Self.width
                        + Int(count_trailing_zeros(self.pending))
                    )
                    self.pending &= self.pending - 1
                    # An escaped byte is content even if the mask marks it.
                    if pos >= start:
                        return pos
                i = max(self.after, start)
                if i > len(data) - Self.width:
                    break
                # SAFETY: the entire group fits. UInt8 requires only byte alignment.
                var group = src.unsafe_load[width=Self.width](i)
                self.after = i + Self.width
                self.pending = _lane_mask(
                    test.matches[Self.width](
                        rebind[SIMD[P.dtype, Self.width]](group)
                    )
                )
        return i + _find_lane[1, True](data[i:], test)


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
            var hits = _Hits[width]()
            while True:
                i = hits.next(raw, i, _Delimiter[_Run.quoted]())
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


def _expand[
    width: Int
](mut out: String, text: StringSpan, base: Int) raises INFOError:
    comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid INFO width"
    var raw = text.as_bytes()
    var i = 0
    var letters = StringSpan("0abfnrtv").as_bytes()
    var decoded = StringSpan("\0\x07\x08\x0c\n\r\t\x0b")
    var hits = _Hits[width]()
    while i < len(raw):
        var slash = hits.next(raw, i, _Equals[DType.uint8](92))
        if i == 0 and slash < len(raw) and not out:
            # One bound for this fragment. Never force exact growth
            # on every continuation of an already nonempty string.
            out.reserve_bytes(len(raw))
        out.write(text[byte=i:slash])
        if slash == len(raw):
            return
        var k = 0
        if slash + 1 == len(raw):
            raise INFOError.bad_escape(base + slash)
        var letter = raw[slash + 1]
        if letter == 34 or letter == 92 or letter == 39:
            out.write(text[byte = slash + 1 : slash + 2])
            i = slash + 2
            continue
        while k < len(letters) and letters[k] != letter:
            k += 1
        if k == len(letters):
            raise INFOError.bad_escape(base + slash)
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
            token._append[width](tree._node(last).value)
            continuing = token.continuation >= 0
            data_line = -1
        else:
            if token.continuation >= 0:
                raise INFOError.key_continuation(token.continuation)
            if depth >= max_depth:
                raise INFOError.depth_limit(token.start)
            if len(tree) - 1 >= max_nodes:
                raise INFOError.node_limit(token.start)
            var key = token.decoded[width]()
            last = tree._append(parent, key^, String(), PropertyKind.automatic)
            data_line = token.line
    if continuing:
        raise INFOError.expected_fragment(source.byte_length())
    if parent:
        raise INFOError.missing_close(source.byte_length())
    return tree^


def unescape_info[
    width: Int = 1
](fragment: StringSpan) raises INFOError -> String:
    """Decode INFO escapes in a borrowed fragment without quote processing.

    An incomplete or unknown escape raises at its backslash. Preserve
    other bytes and empty text. O(1+bytes) work and independent space.
    """
    var out = String()
    _expand[width](out, fragment, 0)
    return out^


@fieldwise_init
struct _NeedsEscape(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, c: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        return c.eq(0) | c.eq(34) | c.eq(92) | (c.ge(7) & c.le(13) & c.ne(9))


@fieldwise_init
struct _Output(Movable):
    var text: String
    var limit: Int

    def finish(mut self) -> String:
        var result = self.text^
        self.text = String()
        return result^

    def put(mut self, part: StringSpan) raises INFOError:
        if part.byte_length() > self.limit - self.text.byte_length():
            raise INFOError.output_limit()
        self.text.write(part)

    def escape[width: Int](mut self, text: StringSpan) raises INFOError:
        comptime assert width in (1, 2, 4, 8, 16, 32, 64), "invalid INFO width"
        var raw = text.as_bytes()
        var i = 0
        var hits = _Hits[width]()
        while i < len(raw):
            var pos = hits.next(raw, i, _NeedsEscape())
            self.put(text[byte=i:pos])
            if pos == len(raw):
                break
            var c = raw[pos]
            if c == 0:
                self.put("\\0")
            elif c == 34:
                self.put('\\"')
            elif c == 92:
                self.put("\\\\")
            else:
                # The predicate selected a control from 7 to 13 except HT.
                var offset = 2 * (Int(c) - 7)
                var codes = StringSpan("\\a\\b\\t\\n\\v\\f\\r")
                self.put(codes[byte = offset : offset + 2])
            i = pos + 1


def escape_info[
    width: Int = 1
](text: StringSpan, *, max_bytes: Int = Int.max) raises INFOError -> String:
    """Return escaped INFO content without quotes, borrowing input for this call.

    Empty gives empty. Reject negative or exceeded byte limits without
    publishing a partial string. O(1+bytes) time and independent space.
    """
    if max_bytes < 0:
        raise INFOError.invalid_limit()
    var output = _Output(String(), max_bytes)
    output.escape[width](text)
    return output.finish()


@fieldwise_init
struct _NeedsQuotes(LanePredicate):
    comptime dtype = DType.uint8

    def matches[width: Int](self, c: SIMD[.uint8, width]) -> SIMD[.bool, width]:
        # Other whitespace (LF, CR, VT and FF) will be escaped.
        return c.eq(9) | c.eq(32) | c.eq(34) | c.eq(59) | c.eq(123) | c.eq(125)


def _field[
    width: Int, key: Bool
](
    mut out: _Output, text: StringSpan, quoted_key: Bool = False
) raises INFOError -> Bool:
    var raw = text.as_bytes()
    var quote = len(raw) == 0
    if not quote:
        comptime if key:
            # Never emit a line-leading directive.
            quote = raw[0] == 35
        else:
            # A backslash after a quoted key is a continuation marker.
            quote = quoted_key and Bool(_NeedsEscape().matches[1](raw[0]))
        quote = quote or _find_lane[width, True, False, False](
            raw, _NeedsQuotes()
        ) < len(raw)
    if quote:
        out.put('"')
    out.escape[width](text)
    if quote:
        out.put('"')
    return quote


def _indent(mut out: _Output, count: Int, depth: Int) raises INFOError:
    if depth and count > (out.limit - out.text.byte_length()) // depth:
        raise INFOError.output_limit()
    var left = depth * count
    var spaces = StringSpan(
        "                                                                "
    )
    while left >= spaces.byte_length():
        out.put(spaces)
        left -= spaces.byte_length()
    if left:
        out.put(spaces[byte=:left])


def write_property_info[
    width: Int = 1
](
    tree: PropertyTree,
    *,
    indent: Int = 4,
    max_bytes: Int = Int.max,
) raises INFOError -> String:
    """Write all children in order, preserving mixed values and repeated keys.

    Borrow the tree and ignore serialization hints. Require empty root
    data and nonnegative limits. Empty gives empty. Return a complete
    owned string or raise. O(1+nodes+output bytes) time and O(1+depth)
    traversal scratch for fixed width, excluding the growing output.
    """
    if indent < 0 or max_bytes < 0:
        raise INFOError.invalid_limit()
    if tree._node(0).value:
        raise INFOError.root_value()
    var out = _Output(String(), max_bytes)
    var resume = List[Int]()
    var parent = 0
    var child = 0
    while True:
        ref siblings = tree._node(parent).children
        if child == len(siblings):
            if not parent:
                break
            child = resume.pop()
            parent = tree._node(parent).parent
            _indent(out, indent, len(resume))
            out.put("}\n")
            continue
        var i = siblings[child]
        child += 1
        ref item = tree._node(i)
        _indent(out, indent, len(resume))
        var quoted = _field[width, True](out, item.key)
        if item.value or not item.children:
            out.put(" ")
            _ = _field[width, False](out, item.value, quoted)
        out.put("\n")
        if item.children:
            _indent(out, indent, len(resume))
            out.put("{\n")
            resume.append(child)
            parent = i
            child = 0
    return out.finish()
