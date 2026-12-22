"""Linear prefix search and original-offset transformations. See docs/search-replace.md."""

from std.collections import ImmSpan
from std.sys import size_of


union SearchError(Equatable, ImplicitlyCopyable, Writable):
    """Unrepresentable table or invalid pattern at the given byte offset."""

    case table_too_large()
    case dangling_escape(Int)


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


struct WildcardPattern(Copyable, Movable):
    """Own a whole-string wildcard pattern over Unicode scalar values.

    One Int per compiled token. No input borrow escapes. Deep copies take
    O(1+t) time and space for t tokens, moves O(1). No public mutation.
    """

    var _tokens: List[Int]

    def __init__(out self, pattern: StringSpan) raises SearchError:
        """Compile in O(1+pattern bytes) time and O(1) extra scratch.

        '?' matches one scalar, '*' matches zero or more. Backslash quotes
        any next scalar. Reject a final unpaired backslash at its byte
        offset, then check table size. Empty matches only empty.
        """
        var tokens = List[Int]()
        var count = _tokens[False](pattern, tokens)
        if count > Int.max // size_of[Int]():
            raise SearchError.table_too_large()
        tokens.reserve(count)
        _ = _tokens[True](pattern, tokens)
        self._tokens = tokens^

    def token_count(self) -> Int:
        """O(1) length after unescaping and compressing adjacent stars."""
        return len(self._tokens)

    def matches(self, text: StringSpan) -> Bool:
        """Test the entire text without captures or normalization.

        Empty text matches iff all tokens are stars. For n input scalars
        and t tokens use O((1+n)(1+t)) time and O(1+t) local scratch.
        Retain no references and never change the pattern or text.
        """
        var row = List[Bool](length=len(self._tokens) + 1, fill=False)
        row[0] = True
        for j in range(len(self._tokens)):
            row[j + 1] = row[j] and self._tokens[j] == _STAR
        for cp in text.codepoints():
            var diagonal = row[0]
            row[0] = False
            for j in range(len(self._tokens)):
                var above = row[j + 1]
                var token = self._tokens[j]
                if token == _STAR:
                    row[j + 1] = above or row[j]
                else:
                    row[j + 1] = diagonal and (
                        token == _ONE or token == Int(cp)
                    )
                diagonal = above
        return row[len(self._tokens)]
