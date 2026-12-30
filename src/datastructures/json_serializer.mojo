"""Resumable JSON byte output. See docs/json.md."""

from std.bit import count_trailing_zeros
from std.collections import Array, ImmSpan, MutSpan
from ._lane_mask import _lane_mask
from .json_tree import JSONDocument, JSONKind


def _escape_byte(
    c: UInt8, mut escape: Array[UInt8, 5], mut pending: Int
) -> UInt8:
    # Store only the suffix after the slash, in reverse output order.
    if c == 34 or c == 92:
        escape[0] = c
    elif c >= 32:
        return c
    elif c == 8:
        escape[0] = 98
    elif c == 9:
        escape[0] = 116
    elif c == 10:
        escape[0] = 110
    elif c == 12:
        escape[0] = 102
    elif c == 13:
        escape[0] = 114
    else:
        escape[0] = StringSpan("0123456789abcdef").as_bytes()[Int(c & 15)]
        escape[1] = 48 + (c >> 4)
        escape[2] = 48
        escape[3] = 48
        escape[4] = 117
        pending = 5
        return 92
    pending = 1
    return 92


@fieldwise_init
struct _JSONOutput[E: ImplicitlyCopyable & Writable & Deinitable](Movable):
    var bytes: List[UInt8]
    var limit: Int
    var overflow: Self.E

    def put(mut self, c: UInt8) raises Self.E:
        if len(self.bytes) >= self.limit:
            raise self.overflow
        self.bytes.append(c)

    def quote[width: Int](mut self, text: StringSpan) raises Self.E:
        self.put(34)
        var pending = 0
        var escape = Array[UInt8, 5](fill=0)
        var raw = text.as_bytes()
        var i = 0
        while i < len(raw):
            comptime if width > 1:
                var start = i
                while i <= len(raw) - width:
                    # SAFETY: this full group fits inside the borrowed
                    # string. Continuation bytes never need escaping.
                    var c = raw.unsafe_ptr().unsafe_load[width=width](i)
                    var mask = _lane_mask(c.lt(32) | c.eq(34) | c.eq(92))
                    if mask:
                        i += Int(count_trailing_zeros(mask))
                        break
                    i += width
                if i > start:
                    if i - start > self.limit - len(self.bytes):
                        raise self.overflow
                    self.bytes.extend(raw[start:i])
                    if i == len(raw):
                        break
            self.put(_escape_byte(raw[i], escape, pending))
            i += 1
            while pending:
                pending -= 1
                self.put(escape[pending])
        self.put(34)

    def literal(mut self, text: StringSpan) raises Self.E:
        if text.byte_length() > self.limit - len(self.bytes):
            raise self.overflow
        self.bytes.extend(text.as_bytes())

    def finish(deinit self) -> String:
        # SAFETY: callers append only complete JSON. Non-ASCII runs
        # are valid UTF-8 and escapes replace only ASCII bytes.
        return String(unsafe_from_utf8=ImmSpan(self.bytes))


enum _Part(Equatable, ImplicitlyCopyable):
    case value
    case key
    case key_bytes
    case colon
    case string_bytes
    case literal
    case comma
    case close
    case done


@fieldwise_init
struct _Frame(ImplicitlyCopyable):
    var object: Bool
    var remaining: Int


struct JSONSerializer[origin: ImmOrigin](Movable):
    """Emit one document incrementally, borrowing it for the iterator lifetime.

    Compact UTF-8. Preserve source order, duplicate pairs and numeric
    spellings. Escape controls, quotation marks and backslashes. Never
    retain a destination span. O(d+1) scratch at peak depth d. Constant
    time move. Output chunks can end inside UTF-8 or an escape.
    """

    var _doc: Pointer[JSONDocument, Self.origin]
    var _stack: List[_Frame]
    var _part: _Part
    var _node: Int
    var _at: Int
    var _escape: Array[UInt8, 5]
    var _pending: Int

    def __init__(out self, ref[Self.origin] doc: JSONDocument):
        """Start at the root in O(1), without copying the tree."""
        self._doc = Pointer(to=doc)
        self._stack = List[_Frame]()
        self._part = _Part.value
        self._node = 0
        self._at = 0
        self._escape = {fill = 0}
        self._pending = 0

    def done(self) -> Bool:
        """True immediately after the final byte, in O(1)."""
        return self._part == _Part.done

    def reset(mut self):
        """Restart this document in O(d+1), retaining stack capacity."""
        self._stack.clear()
        self._part = _Part.value
        self._node = 0
        self._at = 0
        self._pending = 0

    def _complete(mut self):
        if not self._stack:
            self._part = _Part.done
        elif self._stack[len(self._stack) - 1].remaining:
            self._part = _Part.comma
        else:
            self._part = _Part.close

    def _next(mut self) -> UInt8:
        if self._pending:
            self._pending -= 1
            return self._escape[self._pending]
        if self._part == _Part.comma:
            self._stack[len(self._stack) - 1].remaining -= 1
            self._node += 1
            self._part = _Part.key if self._stack[
                len(self._stack) - 1
            ].object else _Part.value
            return 44
        if self._part == _Part.close:
            var obj = self._stack.pop().object
            self._complete()
            return 125 if obj else 93
        if self._part == _Part.key:
            self._part = _Part.key_bytes
            self._at = 0
            return 34
        if self._part == _Part.colon:
            self._part = _Part.value
            return 58

        var doc = self._doc
        ref node = doc[]._nodes[self._node]
        if self._part == _Part.key_bytes or self._part == _Part.string_bytes:
            var key = self._part == _Part.key_bytes
            var data = node.name.as_bytes() if key else node.text.as_bytes()
            if self._at == len(data):
                if key:
                    self._part = _Part.colon
                else:
                    self._complete()
                return 34
            var c = data[self._at]
            self._at += 1
            return _escape_byte(c, self._escape, self._pending)

        var kind = node.kind
        if self._part == _Part.value:
            self._at = 0
            if kind == JSONKind.object or kind == JSONKind.array:
                var obj = kind == JSONKind.object
                var count = len(doc[]._branches[node.branch].children)
                self._stack.append(_Frame(obj, max(count - 1, 0)))
                if count:
                    # In preorder the next unseen node is always one ahead.
                    self._node += 1
                    self._part = _Part.key if obj else _Part.value
                else:
                    self._part = _Part.close
                return 123 if obj else 91
            if kind == JSONKind.string:
                self._part = _Part.string_bytes
                return 34
            self._part = _Part.literal

        var c: UInt8
        var size: Int
        if kind == JSONKind.number:
            c = node.text.as_bytes()[self._at]
            size = node.text.byte_length()
        elif kind == JSONKind.true_value:
            c = StringSpan("true").as_bytes()[self._at]
            size = 4
        elif kind == JSONKind.false_value:
            c = StringSpan("false").as_bytes()[self._at]
            size = 5
        else:
            c = StringSpan("null").as_bytes()[self._at]
            size = 4
        self._at += 1
        if self._at == size:
            self._complete()
        return c

    def write(mut self, destination: MutSpan[UInt8, _]) -> Int:
        """Fill available bytes up to completion and return the count written.

        No effect on empty input or after completion. Leave any unused suffix
        untouched. O(1+w) amortized for w output bytes. A stack growth may
        also copy O(d) active frames. Resume with any new destination.
        """
        var count = 0
        while count < len(destination) and not self.done():
            destination[count] = self._next()
            count += 1
        return count
