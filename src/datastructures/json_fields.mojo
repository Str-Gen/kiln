"""Streaming JSON member selection. See docs/workloads.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .json import JSONValidator, JSONToken, JSONTokenKind, JSONError, _Next
from .json_tree import _decode


@fieldwise_init
struct JSONFieldPart(ImplicitlyCopyable):
    """Absolute raw bytes [start,end) in the current chunk, in source order.

    record is the root array index or zero for a root object. field is
    the first matching selector index. is_final closes this value, even
    for an empty range ending a number exactly on a chunk boundary.
    No retained references. Constant-size owned metadata.
    """

    var record: Int
    var field: Int
    var start: Int
    var end: Int
    var is_final: Bool


@fieldwise_init
struct _Name(Copyable, Movable):
    var text: List[UInt8]
    var position: Int


def _less(a: ImmSpan[UInt8, _], b: ImmSpan[UInt8, _]) -> Bool:
    for i in range(min(len(a), len(b))):
        if a[i] != b[i]:
            return a[i] < b[i]
    return len(a) < len(b)


def _before(a: _Name, b: _Name) -> Bool:
    return _less(a.text, b.text)


def _skip(chunk: ImmSpan[UInt8, _], var i: Int) -> Int:
    while i < len(chunk):
        var c = chunk[i]
        if c != 32 and c != 9 and c != 10 and c != 13:
            break
        i += 1
    return i


struct _Selection(Movable):
    var _names: List[_Name]
    var _name_bytes: Int
    var _limit: Int
    var _key: List[UInt8]
    var _key_start: Int
    var _value_start: Int
    var _seen: Bool
    var _field: Int
    var _level: Int
    var _object: Bool
    var _depth: Int
    var _record: Int

    def __init__(out self, names: ImmSpan[String, _]):
        var stored = List[_Name](capacity=len(names))
        var total = 0
        var limit = 0
        for i in range(len(names)):
            var n = names[i].byte_length()
            var raw = List[UInt8](capacity=n)
            raw.extend(names[i].as_bytes())
            total += raw.capacity()
            stored.append(_Name(raw^, i))
            # Each encoded scalar takes at most six bytes per byte
            # of its UTF-8 spelling, plus the two enclosing quotes.
            limit = max(
                limit, 6 * n + 2 if n <= (Int.max - 2) // 6 else Int.max
            )
        sort[stable=True](stored, _before)
        self._names = stored^
        self._name_bytes = total
        self._limit = limit
        self._key = List[UInt8]()
        self._key_start = -1
        self._value_start = -1
        self._seen = False
        self._field = -1
        self._level = 1
        self._object = False
        self._depth = 0
        self._record = 0

    def _reset(mut self):
        self._key.clear()
        self._key_start = -1
        self._value_start = -1
        self._seen = False
        self._field = -1
        self._level = 1
        self._object = False
        self._depth = 0
        self._record = 0

    def _lookup(self, raw: ImmSpan[UInt8, _]) -> Int:
        # Only complete keys accepted by the strict validator reach here.
        var text = _decode(raw)
        var bytes = text.as_bytes()
        var lo = 0
        var hi = len(self._names)
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if _less(self._names[mid].text, bytes):
                lo = mid + 1
            else:
                hi = mid
        if lo < len(self._names) and self._names[lo].text[:] == bytes:
            return self._names[lo].position
        return -1

    def _select(mut self, t: JSONToken, chunk: ImmSpan[UInt8, _], base: Int):
        self._field = -1
        if t.end - t.start <= self._limit:
            if t.start >= base:
                self._field = self._lookup(chunk[t.start - base : t.end - base])
            else:
                # The prefix begins at the opening quote. Each earlier
                # fragment was retained because the full key fits.
                self._key.extend(chunk[: t.end - base])
                self._field = self._lookup(self._key)
        self._key.clear()
        self._key_start = -1

    def _last(mut self, start: Int, end: Int, emit: Some[def(JSONFieldPart)]):
        emit(JSONFieldPart(self._record, self._field, start, end, True))
        self._field = -1
        self._value_start = -1
        self._seen = False

    def _visit(
        mut self,
        t: JSONToken,
        chunk: ImmSpan[UInt8, _],
        base: Int,
        emit: Some[def(JSONFieldPart)],
    ):
        comptime K = JSONTokenKind
        var kind = t.kind
        var opening = kind == K.object_start or kind == K.array_start
        if self._depth == self._level and self._object:
            if kind == K.key:
                self._select(t, chunk, base)
            elif kind == K.colon and self._field >= 0:
                self._value_start = t.end
            elif self._value_start >= 0:
                if opening:
                    self._value_start = t.start
                    self._seen = True
                else:
                    self._last(max(base, t.start), t.end, emit)
            elif kind == K.comma:
                self._key_start = t.end
        if opening:
            if self._depth == 0:
                self._level = 2 if kind == K.array_start else 1
            self._depth += 1
            if self._depth == self._level:
                self._object = kind == K.object_start
                if self._object:
                    self._key_start = t.end
        elif kind == K.object_end or kind == K.array_end:
            if self._depth == self._level:
                self._object = False
                self._key_start = -1
            self._depth -= 1
            if self._depth == self._level and self._value_start >= 0:
                self._last(max(base, self._value_start), t.end, emit)
        elif kind == K.comma and self._depth == 1 and self._level == 2:
            self._record += 1

    def _flush(
        mut self,
        chunk: ImmSpan[UInt8, _],
        base: Int,
        emit: Some[def(JSONFieldPart)],
    ):
        if self._key_start >= 0 and self._limit:
            var i = max(0, self._key_start - base)
            if not self._key:
                i = _skip(chunk, i)
            var take = min(len(chunk) - i, self._limit - len(self._key))
            self._key.extend(chunk[i : i + take])
        if self._value_start >= 0:
            var i = max(0, self._value_start - base)
            if not self._seen:
                i = _skip(chunk, i)
            if i < len(chunk):
                self._seen = True
                emit(
                    JSONFieldPart(
                        self._record,
                        self._field,
                        base + i,
                        base + len(chunk),
                        False,
                    )
                )


def _feed(
    mut parser: JSONValidator,
    mut state: _Selection,
    chunk: ImmSpan[UInt8, _],
    emit: Some[def(JSONFieldPart)],
) raises JSONError:
    var base = parser.consumed()

    def visit(t: JSONToken) {mut state, chunk, base, emit}:
        state._visit(t, chunk, base, emit)

    parser.feed(chunk, visit)
    state._flush(chunk, base, emit)


struct JSONFieldStream(Movable):
    """Validate a document while projecting direct record members.

    A record is the root object or a direct object in the root array.
    Other inputs and skipped subtrees are validated without emission.
    Emit all matching occurrences, preserving their raw spelling.
    Move in O(1). No tree, retained chunks, recursion or value buffer.
    """

    var _parser: JSONValidator
    var _state: _Selection

    def __init__(
        out self, names: ImmSpan[String, _], max_depth: Int = 128
    ) raises JSONError:
        """Own q selector names. Reject negative depth, allow empty names.

        Repeated selectors use the first index. An empty list selects none.
        With maximum name length m bytes and total name length B, use
        O(1+B+q) space and O(1+B+q log(q+1)(m+1)) worst-case time.
        """
        self._parser = JSONValidator(max_depth)
        self._state = _Selection(names)

    def consumed(self) -> Int:
        """Return the next absolute input byte in O(1), initially zero."""
        return self._parser.consumed()

    def retained_bytes(self) -> Int:
        """Count inline state plus live buffer capacities in bytes, O(1).

        Exclude allocator overhead, temporary storage and caller data.
        """
        return (
            size_of[Self]()
            + self._state._names.capacity() * size_of[_Name]()
            + self._state._name_bytes
            + self._state._key.capacity()
            + self._parser._parents.capacity() * size_of[_Next]()
        )

    def reset(mut self):
        """Start a new document with the same selectors and depth bound.

        Retain buffer capacities. O(1+m+d) worst case at depth d.
        """
        self._parser.reset()
        self._state._reset()

    def feed(
        mut self, chunk: ImmSpan[UInt8, _], emit: Some[def(JSONFieldPart)]
    ) raises JSONError:
        """Emit selected ranges inside this chunk, including nested raw bytes.

        Subtract consumed() before the call from offsets to slice the
        chunk. No bytes or callbacks are borrowed beyond the call.
        Empty chunks are inert on live streams. JSONValidator errors
        close the stream, and earlier emissions cannot be rolled back.
        Wait for finish to accept the document. For n bytes in c feeds,
        O(c+n log(q+2)) total time plus callbacks, O(1+d+m) scratch.
        """
        _feed(self._parser, self._state, chunk, emit)

    def finish(mut self) raises JSONError:
        """Require one complete document, then close, in O(1).

        Empty or incomplete input raises unexpected_end. Further calls
        require reset. Every valid selected value ended within feed.
        """
        self._parser.finish()
