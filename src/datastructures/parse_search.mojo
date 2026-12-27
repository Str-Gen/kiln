"""Search and rewrite borrowed byte spans with typed prefix parsers."""
from std.collections import ImmSpan
from .byte_split import ByteRange
from .byte_parser import (
    ByteParser,
    ByteParserError,
    parse_prefix,
    ByteClass,
    ByteBetween,
    RepeatBytes,
    _WIDTH,
)
from .stable_partition import LanePredicate
from ._lane_search import _find_lane


def _search_run[
    P: LanePredicate, //, width: Int
](
    test: P, data: ImmSpan[UInt8, _], start: Int, minimum: Int, maximum: Int
) -> Optional[ByteRange]:
    # Only for pure one-byte predicates. Every suffix of a run
    # shorter than minimum also fails. Skip the entire run and
    # its first following nonmember before seeking another.
    var pos = start
    while True:
        if minimum:
            if len(data) - pos < minimum:
                return None
            pos += _find_lane[width, True](data[pos:], test)
            if len(data) - pos < minimum:
                return None
            if maximum == 1:
                return ByteRange(pos, pos + 1)
        var stop = pos + min(len(data) - pos, maximum)
        # A nonempty rule has already matched its first byte. Handle
        # short runs without loading a second full group.
        var size = Int(minimum > 0)
        while size < 4 and pos + size < stop:
            if not test.matches[1](rebind[Scalar[P.dtype]](data[pos + size])):
                break
            size += 1
        if size == 4 and pos + size < stop:
            size += _find_lane[width, False](data[pos + size : stop], test)
        if size >= minimum:
            return ByteRange(pos, pos + size)
        if size == len(data) - pos:
            return None
        pos += size + 1


def parse_search[
    P: ByteParser
](
    parser: P, data: ImmSpan[UInt8, _], start: Int = 0
) raises ByteParserError -> Optional[ByteRange]:
    """First matching range at or past start, including an empty match at end.

    Validate start even for an empty span. Try at most one prefix per
    candidate position. A failed prefix can overlap a later success.
    """
    if start < 0 or start > len(data):
        raise ByteParserError.invalid_start
    comptime if P == ByteBetween:
        return _search_run[_WIDTH](
            rebind[ByteBetween](parser), data, start, 1, 1
        )
    elif P == ByteClass:
        return _search_run[_WIDTH](rebind[ByteClass](parser), data, start, 1, 1)
    comptime for j in range(5):
        comptime w = (1, 8, 16, 32, 64)[j]
        comptime if P == RepeatBytes[ByteBetween, w]:
            ref rule = rebind[RepeatBytes[ByteBetween, w]](parser)
            return _search_run[w](rule._child, data, start, rule._lo, rule._hi)
        elif P == RepeatBytes[ByteClass, w]:
            ref rule = rebind[RepeatBytes[ByteClass, w]](parser)
            return _search_run[w](rule._child, data, start, rule._lo, rule._hi)
    var i = start
    while True:
        var result = parse_prefix(parser, data, i)
        if result:
            return ByteRange(i, result.offset)
        if i == len(data):
            return None
        i += 1


def parse_search[
    P: ByteParser
](
    parser: P, text: StringSpan, start: Int = 0
) raises ByteParserError -> Optional[ByteRange]:
    """Find a matching byte range in the UTF-8 input."""
    return parse_search(parser, text.as_bytes(), start)


struct _Scan(Movable):
    var _start: Int
    var _done: Bool

    def __init__(out self, start: Int = 0):
        self._start = start
        self._done = False

    def next[
        P: ByteParser
    ](
        mut self, parser: P, data: ImmSpan[UInt8, _]
    ) raises ByteParserError -> Optional[ByteRange]:
        if self._done:
            return None
        var item = parse_search(parser, data, self._start)
        if not item:
            self._done = True
            return None
        var hit = item.value()
        if hit.start == hit.stop:
            # Search progress is independent of the last copied input
            # position. Keep the byte following an empty match intact.
            if hit.stop == len(data):
                self._done = True
            else:
                self._start = hit.stop + 1
        else:
            self._start = hit.stop
        return hit


def parse_matches[
    P: ByteParser
](
    parser: P, data: ImmSpan[UInt8, _], start: Int = 0
) raises ByteParserError -> List[ByteRange]:
    """Collect ordered disjoint matches with owned half-open offsets.

    Resume at each match end or one byte past an empty match.
    Include a final empty match when the grammar accepts it.
    """
    var scan = _Scan(start)
    var hits = List[ByteRange]()
    while True:
        var item = scan.next(parser, data)
        if not item:
            return hits^
        hits.append(item.value())


def parse_matches[
    P: ByteParser
](parser: P, text: StringSpan, start: Int = 0) raises ByteParserError -> List[
    ByteRange
]:
    """Collect matches in UTF-8 bytes."""
    return parse_matches(parser, text.as_bytes(), start)


def parse_split[
    P: ByteParser
](separator: P, data: ImmSpan[UInt8, _]) raises ByteParserError -> List[
    ByteRange
]:
    """Collect field offsets, keeping empty fields around separators.

    Empty input has zero fields. Nonempty input gives one more field
    than the number of matches. No separator bytes are copied.
    """
    var fields = List[ByteRange]()
    if not data:
        return fields^
    var scan = _Scan()
    var cursor = 0
    while True:
        var item = scan.next(separator, data)
        if not item:
            break
        var hit = item.value()
        fields.append(ByteRange(cursor, hit.start))
        cursor = hit.stop
    fields.append(ByteRange(cursor, len(data)))
    return fields^


def parse_split[
    P: ByteParser
](separator: P, text: StringSpan) raises ByteParserError -> List[ByteRange]:
    """Collect field offsets in UTF-8 bytes."""
    return parse_split(separator, text.as_bytes())


def _extend(
    mut output: List[UInt8], piece: ImmSpan[UInt8, _], limit: Int
) raises ByteParserError:
    if len(piece) > limit - len(output):
        raise ByteParserError.too_large
    output.extend(piece)


def parse_replace[
    P: ByteParser
](
    parser: P,
    data: ImmSpan[UInt8, _],
    replacement: ImmSpan[UInt8, _],
    *,
    first_only: Bool = False,
    limit: Int = Int.max,
) raises ByteParserError -> List[UInt8]:
    """Replace disjoint matches with fixed bytes, returning a fresh list.

    Input and replacement may overlap. Stop scanning after the first
    success when requested. A nonnegative limit bounds output length.
    """
    if limit < 0:
        raise ByteParserError.invalid_limit
    var scan = _Scan()
    var output = List[UInt8]()
    var cursor = 0
    while True:
        var item = scan.next(parser, data)
        if not item:
            break
        var hit = item.value()
        _extend(output, data[cursor : hit.start], limit)
        _extend(output, replacement, limit)
        cursor = hit.stop
        if first_only:
            break
    _extend(output, data[cursor:], limit)
    return output^


def parse_replace[
    P: ByteParser
](
    parser: P,
    text: StringSpan,
    replacement: StringSpan,
    *,
    first_only: Bool = False,
    limit: Int = Int.max,
) raises ByteParserError -> List[UInt8]:
    """Rewrite UTF-8 bytes. The result can contain arbitrary byte values."""
    return parse_replace(
        parser,
        text.as_bytes(),
        replacement.as_bytes(),
        first_only=first_only,
        limit=limit,
    )


def parse_transform[
    P: ByteParser
](
    parser: P,
    data: ImmSpan[UInt8, _],
    transform: Some[def(ByteRange) raises -> List[UInt8]],
    *,
    first_only: Bool = False,
    limit: Int = Int.max,
) raises -> List[UInt8]:
    """Call transform once per selected range in order and insert its bytes.

    Enforce the limit on unchanged bytes before the next callback and
    on each returned piece. Propagate errors, discarding the partial
    result. Effects of calls already made remain visible.
    """
    if limit < 0:
        raise ByteParserError.invalid_limit
    var scan = _Scan()
    var output = List[UInt8]()
    var cursor = 0
    while True:
        var item = scan.next(parser, data)
        if not item:
            break
        var hit = item.value()
        _extend(output, data[cursor : hit.start], limit)
        var piece = transform(hit)
        _extend(output, ImmSpan(piece), limit)
        cursor = hit.stop
        if first_only:
            break
    _extend(output, data[cursor:], limit)
    return output^


def parse_transform[
    P: ByteParser
](
    parser: P,
    text: StringSpan,
    transform: Some[def(ByteRange) raises -> List[UInt8]],
    *,
    first_only: Bool = False,
    limit: Int = Int.max,
) raises -> List[UInt8]:
    """Transform UTF-8 byte ranges and return owned bytes."""
    return parse_transform(
        parser, text.as_bytes(), transform, first_only=first_only, limit=limit
    )
