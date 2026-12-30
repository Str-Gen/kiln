"""Bounded DIMACS maximum-flow records. See docs/blue1/read_dimacs.md."""

from std.collections import ImmSpan
from ._flow_network import CapacityEdge, _MAX_FLOW_VERTICES, _MAX_FLOW_EDGES


@fieldwise_init
struct DimacsFlow(Copyable, Movable):
    """Owned zero-based terminals and arcs in record order.

    Construction alone does not validate. Space and copy O(1+edges).
    """

    var vertex_count: Int
    var source: Int
    var sink: Int
    var edges: List[CapacityEdge]


def _error(line: Int, reason: StringSpan) -> Error:
    return Error("DIMACS line " + String(line) + " " + String(reason))


def _space(c: UInt8) -> Bool:
    return c == 32 or c == 9


def _letter(word: ImmSpan[UInt8, _], letter: UInt8) -> Bool:
    return len(word) == 1 and word[0] == letter


@fieldwise_init
struct _Line[o: ImmOrigin](Movable):
    var data: ImmSpan[UInt8, Self.o]
    var line: Int
    var pos: Int

    def token(mut self) -> ImmSpan[UInt8, Self.o]:
        while self.pos < len(self.data) and _space(self.data[self.pos]):
            self.pos += 1
        var start = self.pos
        while self.pos < len(self.data) and not _space(self.data[self.pos]):
            self.pos += 1
        return self.data[start : self.pos]

    def number(mut self) raises -> Int:
        var word = self.token()
        if not len(word):
            raise _error(self.line, "missing number")
        var value = 0
        for c in word:
            var digit = Int(c) - 48
            if digit < 0 or digit > 9 or value > (Int.max - digit) // 10:
                raise _error(self.line, "invalid unsigned decimal or overflow")
            value = value * 10 + digit
        return value

    def vertex(mut self, n: Int) raises -> Int:
        var v = self.number()
        if v < 1 or v > n:
            raise _error(self.line, "vertex outside 1..n")
        return v - 1

    def finish(mut self) raises:
        if len(self.token()):
            raise _error(self.line, "extra field")


def read_dimacs(
    text: StringSpan,
    max_vertices: Int = Int.max,
    max_edges: Int = Int.max,
    max_bytes: Int = Int.max,
) raises -> DimacsFlow:
    """Parse p max, one n s and n t pair, then exactly m a records.

    Borrow UTF-8 bytes. LF or CRLF, final LF optional. Skip blanks and
    c comments. Accept zero edges, loops, parallel edges and capacity
    zero. Reject empty, malformed and oversized input with a line number.
    O(1+bytes) time and O(1+arcs) space, no allocation by declared counts.
    """
    var data = text.as_bytes()
    if (
        min(max_vertices, max_edges, max_bytes) < 0
        or len(data) > max_bytes
        or len(data) == Int.max
    ):
        raise _error(1, "invalid limits or too many bytes")
    var n = -1
    var count = 0
    var source = -1
    var sink = -1
    var edges = List[CapacityEdge]()
    var line = 0
    var start = 0
    while start < len(data):
        line += 1
        var end = start
        while end < len(data) and data[end] != 10:
            end += 1
        var stop = end
        if end < len(data) and stop > start and data[stop - 1] == 13:
            stop -= 1
        var row = _Line[origin_of(data[0])](data[start:stop], line, 0)
        start = end + 1
        var tag = row.token()
        if not len(tag) or _letter(tag, 99):
            continue
        if _letter(tag, 112):
            var kind = row.token()
            if (
                n >= 0
                or len(kind) != 3
                or kind[0] != 109
                or kind[1] != 97
                or kind[2] != 120
            ):
                raise _error(line, "expected one p max header")
            n = row.number()
            count = row.number()
            if (
                n < 2
                or n > min(max_vertices, _MAX_FLOW_VERTICES)
                or count > min(max_edges, _MAX_FLOW_EDGES)
            ):
                raise _error(line, "dimensions outside limits")
        elif n < 0:
            raise _error(line, "missing header")
        elif _letter(tag, 110):
            var v = row.vertex(n)
            var role = row.token()
            if _letter(role, 115) and source < 0 and v != sink:
                source = v
            elif _letter(role, 116) and sink < 0 and v != source:
                sink = v
            else:
                raise _error(line, "invalid or duplicate terminal")
        elif _letter(tag, 97):
            if source < 0 or sink < 0 or len(edges) >= count:
                raise _error(line, "missing terminals or excess arcs")
            var u = row.vertex(n)
            var v = row.vertex(n)
            var capacity = row.number()
            edges.append(CapacityEdge(u, v, Int64(capacity)))
        else:
            raise _error(line, "unknown record")
        row.finish()
    if n < 0 or source < 0 or sink < 0 or len(edges) != count:
        raise _error(line + 1, "incomplete instance")
    return DimacsFlow(n, source, sink, edges^)
