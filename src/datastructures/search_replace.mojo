"""Linear prefix search and original-offset transformations. See docs/search-replace.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .kmp import KMPPattern


union SearchError(Equatable, ImplicitlyCopyable, Writable):
    """Size failure, bad pattern byte offset or invalid edit index."""

    case table_too_large()
    case dangling_escape(Int)
    case invalid_edit(Int)
    case output_limit()


def _z_prefixes(
    n: Int, same: Some[def(Int, Int) -> Bool]
) raises SearchError -> List[Int]:
    if n > Int.max // size_of[Int]():
        raise SearchError.table_too_large()
    var lengths = List[Int](length=n, fill=0)
    if n:
        lengths[0] = n
    var left = 0
    var right = 0
    for i in range(1, n):
        var count = 0
        if i < right:
            count = min(right - i, lengths[i - left])
            if count < right - i:
                lengths[i] = count
                continue
        while count < n - i and same(count, i + count):
            count += 1
        lengths[i] = count
        if i + count > right:
            left = i
            right = i + count
    return lengths^


def z_array[
    T: AnyType
](
    data: ImmSpan[T, _], equal: Some[def(T, T) -> Bool]
) raises SearchError -> List[Int]:
    """Own the longest common prefix lengths of data with each suffix.

    For n symbols return n entries, first n when nonempty. Require stable
    equivalence. No element copies, mutation or retained borrows. O(1+n)
    work, at most 2(n-1) comparisons for n>0 and O(1) scratch beyond
    the result. Reject an unrepresentable result size before comparing.
    """

    def same(i: Int, j: Int) {data, equal} -> Bool:
        return equal(data[i], data[j])

    return _z_prefixes(len(data), same)


def z_array[T: Equatable](data: ImmSpan[T, _]) raises SearchError -> List[Int]:
    """As z_array(data,equal), using == as the equivalence relation."""
    return z_array(data, lambda a, b: a == b)


def rotation_offsets[
    T: AnyType
](
    source: ImmSpan[T, _], target: ImmSpan[T, _], equal: Some[def(T, T) -> Bool]
) raises SearchError -> List[Int]:
    """Own all distinct left offsets that transform source to target.

    Require stable equivalence. Return increasing offsets in [0,n) for
    equal nonzero lengths, [0] for two empty inputs, none on mismatch.
    Check table size before comparisons. O(1+n) time and space, at most
    6n comparisons and no symbol copies or mutation. Retain no borrows.
    """
    var n = len(source)
    if n != len(target):
        return List[Int]()
    if n == 0:
        return [0]
    if n > (Int.max // size_of[Int]() + 1) // 3:
        raise SearchError.table_too_large()

    # Read target + source + source[:-1] without a separator. Matches
    # may extend past the target. Only their first n symbols matter.
    def same(i: Int, j: Int) {target, source, n, equal} -> Bool:
        if j < n:
            return equal(target[i], target[j])
        var right = j - n if j < 2 * n else j - 2 * n
        if i < n:
            return equal(target[i], source[right])
        var left = i - n if i < 2 * n else i - 2 * n
        return equal(source[left], source[right])

    var lengths = _z_prefixes(3 * n - 1, same)
    var offsets = List[Int]()
    for k in range(n):
        if lengths[n + k] >= n:
            offsets.append(k)
    return offsets^


def rotation_offsets[
    T: Equatable
](source: ImmSpan[T, _], target: ImmSpan[T, _]) raises SearchError -> List[Int]:
    """As rotation_offsets(source,target,equal), using == as equivalence."""
    return rotation_offsets(source, target, lambda a, b: a == b)


comptime _ONE = -1
comptime _STAR = -2


def _tokens[
    write: Bool
](pattern: StringSpan, mut tokens: List[Int]) raises SearchError -> Int:
    var escaped = False
    var prev_star = False
    var count = 0
    for cp in pattern.codepoints():
        var token = Int(cp)
        if escaped:
            escaped = False
        elif token == 92:
            escaped = True
            continue
        elif token == 63:
            token = _ONE
        elif token == 42:
            if prev_star:
                continue
            token = _STAR
        prev_star = token == _STAR
        count += 1
        comptime if write:
            tokens.append(token)
    if escaped:
        raise SearchError.dangling_escape(pattern.byte_length() - 1)
    return count


struct _Piece(Copyable, Movable):
    # Tokens [first, last) between two stars. Without '?' they are also
    # compiled as UTF-8 bytes, which match exactly at scalar boundaries.
    var first: Int
    var last: Int
    var literal: Optional[KMPPattern[UInt8]]

    def __init__(out self, tokens: List[Int], first: Int, last: Int):
        self.first = first
        self.last = last
        self.literal = None
        var text = String()
        for i in range(first, last):
            if tokens[i] == _ONE:
                return
            text.write(chr(tokens[i]))
        self.literal = KMPPattern[UInt8](text.as_bytes())


def _scalar_width(lead: UInt8) -> Int:
    # Byte count of a scalar in valid UTF-8.
    return 1 if lead < 0xC0 else 2 if lead < 0xE0 else 3 if lead < 0xF0 else 4


def _scalar_at(text: ImmSpan[UInt8, _], i: Int, width: Int) -> Int:
    if width == 1:
        return Int(text[i])
    var value = Int(text[i]) & (0x7F >> width)
    for k in range(1, width):
        value = (value << 6) | Int(text[i + k] & 0x3F)
    return value


comptime _MISMATCH = -1
comptime _EXHAUSTED = -2


struct WildcardPattern(Copyable, Movable):
    """Own a whole-string wildcard pattern over Unicode scalar values.

    Store one Int per compiled token and one per literal byte between
    stars. No input borrow escapes. Deep copies take O(1+t) time and space
    for t tokens, moves O(1). No public mutation.
    """

    var _tokens: List[Int]
    # Token counts before the first star and after the last. Without a star
    # the prefix holds everything.
    var _prefix: Int
    var _suffix: Int
    var _pieces: List[_Piece]

    def __init__(out self, pattern: StringSpan) raises SearchError:
        """Compile in O(1+pattern bytes) time and scratch.

        '?' matches one scalar, '*' matches zero or more. Backslash quotes
        any next scalar. Reject a final unpaired backslash at its byte
        offset, then check table size. Empty matches only empty.
        """
        var tokens = List[Int]()
        var count = _tokens[False](pattern, tokens)
        # A scalar has at most four bytes, each with a border length.
        if count > Int.max // (4 * size_of[Int]()):
            raise SearchError.table_too_large()
        tokens.reserve(count)
        _ = _tokens[True](pattern, tokens)
        self._prefix = count
        self._suffix = 0
        self._pieces = List[_Piece]()
        var previous = -1
        for i in range(count):
            if tokens[i] != _STAR:
                continue
            if previous < 0:
                self._prefix = i
            else:
                # Adjacent stars were merged, so the piece is nonempty.
                self._pieces.append(_Piece(tokens, previous + 1, i))
            previous = i
            self._suffix = count - i - 1
        self._tokens = tokens^

    def token_count(self) -> Int:
        """O(1) length after unescaping and compressing adjacent stars."""
        return len(self._tokens)

    def _match_at(
        self, text: ImmSpan[UInt8, _], var i: Int, first: Int, last: Int
    ) -> Int:
        # Match star-free tokens from byte i. Return the end offset.
        for k in range(first, last):
            if i == len(text):
                return _EXHAUSTED
            var width = _scalar_width(text[i])
            var token = self._tokens[k]
            if token != _ONE and token != _scalar_at(text, i, width):
                return _MISMATCH
            i += width
        return i

    def _find_piece(
        self, piece: _Piece, text: ImmSpan[UInt8, _], var i: Int
    ) -> Int:
        # End of the leftmost occurrence from byte i on, or negative.
        if piece.literal:
            ref literal = piece.literal.value()
            var offset = literal.find_first(text[i:])
            if not offset:
                return _MISMATCH
            return i + offset.value() + len(literal)
        while i < len(text):
            var end = self._match_at(text, i, piece.first, piece.last)
            # Too little text here leaves too little at every later start.
            if end != _MISMATCH:
                return end
            i += _scalar_width(text[i])
        return _MISMATCH

    def matches(self, text: StringSpan) -> Bool:
        """Test the entire text without captures or normalization.

        Empty text matches iff all tokens are stars. For b text bytes and t
        tokens use O(1+b+t) worst-case time when no '?' occurs between two
        stars. In general use O(1+t+b(1+u)) time, where u is the longest
        run between stars that has a '?'. O(1) scratch. Retain no
        references and never change the pattern or text.
        """
        var bytes = text.as_bytes()
        var i = self._match_at(bytes, 0, 0, self._prefix)
        if i < 0:
            return False
        if self._prefix == len(self._tokens):
            return i == len(bytes)
        # Step back over the scalars that the fixed end must match.
        var stop = len(bytes)
        for _ in range(self._suffix):
            if stop == i:
                return False
            stop -= 1
            while bytes[stop] & 0xC0 == 0x80:
                stop -= 1
        var count = len(self._tokens)
        if self._match_at(bytes, stop, count - self._suffix, count) < 0:
            return False
        # Taking the leftmost occurrence leaves the most text for the rest.
        for piece in self._pieces:
            i = self._find_piece(piece, bytes[:stop], i)
            if i < 0:
                return False
        return True


@fieldwise_init
struct TextEdit(Copyable, Movable):
    """Replace original UTF-8 bytes [start,stop) with an owned String.

    Both endpoints must be scalar boundaries. Equal endpoints insert.
    A copy uses String value semantics. Moves are constant-time.
    """

    var start: Int
    var stop: Int
    var replacement: String


def _edited_size(
    source: StringSpan, edits: ImmSpan[TextEdit, _], limit: Int
) raises SearchError -> Int:
    var data = source.as_bytes()
    var cursor = 0
    var total = 0
    for i in range(len(edits)):
        ref edit = edits[i]
        var start = edit.start
        var stop = edit.stop
        if start < cursor or stop < start or stop > len(data):
            raise SearchError.invalid_edit(i)
        if (start < len(data) and (data[start] & 192) == 128) or (
            stop < len(data) and (data[stop] & 192) == 128
        ):
            raise SearchError.invalid_edit(i)
        var gap = start - cursor
        var size = edit.replacement.byte_length()
        if gap > limit - total or size > limit - total - gap:
            raise SearchError.output_limit()
        total += gap + size
        cursor = stop
    if len(data) - cursor > limit - total:
        raise SearchError.output_limit()
    return total + (len(data) - cursor)


def apply_text_edits(
    mut text: String, edits: ImmSpan[TextEdit, _], max_bytes: Int = Int.max
) raises SearchError:
    """Apply ordered nonoverlapping edits against the original UTF-8 bytes.

    Multiple insertions at the next start retain input order. Empty edits
    keep the input subject to the same output byte limit. Reject negative
    limits, bad ranges and excessive sizes before mutation, including on
    empty input. Reserve 15 bytes of Int headroom for pinned String storage.
    Success with edits replaces storage and invalidates prior text views.
    Retain no references. O(1+edit count+result bytes) time and O(1)
    scratch apart from the new String. The original lives until commit.
    """
    if max_bytes < 0:
        raise SearchError.output_limit()
    var size = _edited_size(text, edits, min(max_bytes, Int.max - 15))
    if not edits:
        return
    var built = String(capacity_bytes=size)
    var cursor = 0
    for edit in edits:
        built.write(StringSpan(text)[byte = cursor : edit.start])
        built.write(edit.replacement)
        cursor = edit.stop
    built.write(StringSpan(text)[byte=cursor:])
    text = built^
