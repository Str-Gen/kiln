"""Sparse streaming byte-pattern automaton. See docs/blue1/aho_corasick.md."""

from std.collections import ImmSpan
from std.memory import ArcPointer
from std.sys import size_of


@fieldwise_init
struct PatternMatch(Copyable, Equatable, Movable):
    """Pattern index and absolute byte interval [start,end), possibly empty."""

    var pattern_id: Int
    var start: Int
    var end: Int

    def __eq__(self, other: Self) -> Bool:
        """Compare all three fields in O(1)."""
        return (
            self.pattern_id == other.pattern_id
            and self.start == other.start
            and self.end == other.end
        )


@fieldwise_init
struct _State(Movable):
    var byte: UInt8
    var child: Int
    var sibling: Int
    var depth: Int
    var failure: Int
    var output: Int
    var ids: List[Int]


@fieldwise_init
struct _Machine(Movable):
    var nodes: List[_State]
    var patterns: Int


def _child(nodes: List[_State], node: Int, byte: UInt8) -> Int:
    var i = nodes[node].child
    while i != -1 and nodes[i].byte != byte:
        i = nodes[i].sibling
    return i


def _advance(nodes: List[_State], var node: Int, byte: UInt8) -> Int:
    while True:
        var child = _child(nodes, node, byte)
        if child != -1:
            return child
        if not node:
            return 0
        node = nodes[node].failure


def _build_links(mut nodes: List[_State]):
    # A FIFO visits states by depth. Root transitions fail back to root.
    var queue = List[Int](capacity=len(nodes))
    queue.append(0)
    var head = 0
    while head < len(queue):
        var parent = queue[head]
        head += 1
        var i = nodes[parent].child
        while i != -1:
            var f = _advance(
                nodes, nodes[parent].failure, nodes[i].byte
            ) if parent else 0
            nodes[i].failure = f
            nodes[i].output = f if len(nodes[f].ids) else nodes[f].output
            queue.append(i)
            i = nodes[i].sibling


def _emit(
    nodes: List[_State], var node: Int, end: Int, mut hits: List[PatternMatch]
) raises:
    comptime limit = Int.max // size_of[PatternMatch]()
    while node != -1:
        ref state = nodes[node]
        if len(state.ids) > limit - len(hits):
            raise Error("too many Aho-Corasick matches")
        var need = len(hits) + len(state.ids)
        if need > hits.capacity():
            hits.reserve(min(limit, max(need, 2 * hits.capacity())))
        for id in state.ids:
            hits.append(PatternMatch(id, end - state.depth, end))
        node = state.output


struct AhoScanner(Copyable, Movable):
    """Independent byte stream over shared immutable pattern states.

    Copy in O(1) to fork a stream. Empty patterns match each boundary
    once per ID. The first feed includes boundary zero even when empty.
    """

    var _machine: ArcPointer[_Machine]
    var _node: Int
    var _offset: Int
    var _started: Bool

    def __init__(out self, machine: AhoCorasick):
        """Share the machine and start at boundary zero in O(1)."""
        self._machine = machine._machine.copy()
        self._node = 0
        self._offset = 0
        self._started = False

    def offset(self) -> Int:
        """Return the number of bytes consumed since reset in O(1)."""
        return self._offset

    def reset(mut self):
        """Forget the stream and restore the initial boundary in O(1)."""
        self._node = 0
        self._offset = 0
        self._started = False

    def feed(mut self, chunk: List[UInt8]) raises -> List[PatternMatch]:
        """Borrow a List as for Span. Emit all new matches, including overlaps.
        """
        return self.feed(Span(chunk))

    def feed(mut self, chunk: ImmSpan[UInt8, _]) raises -> List[PatternMatch]:
        """Emit detached matches ordered by end, longer first, then ID.

        O(1+bytes+matches) amortized, plus starting depth in the worst
        case. O(1) work space plus output. Reject offset or output
        overflow before advancing. Empty feeds after the first do nothing.
        """
        if len(chunk) > Int.max - self._offset:
            raise Error("Aho-Corasick stream offset overflow")
        ref nodes = self._machine.ptr()[].nodes
        var hits = List[PatternMatch]()
        var node = self._node
        var end = self._offset
        if not self._started:
            _emit(nodes, 0, 0, hits)
        for byte in chunk:
            node = _advance(nodes, node, byte)
            end += 1
            _emit(nodes, node, end, hits)
        self._node = node
        self._offset = end
        self._started = True
        return hits^


struct AhoCorasick(Copyable, Movable, Sized):
    """Compile arbitrary byte patterns into a shared sparse automaton.

    IDs are input indices. Copy in O(1), release the last machine or
    scanner in O(1+states+pattern count). No input borrows escape.
    """

    var _machine: ArcPointer[_Machine]

    def __init__(out self, patterns: List[List[UInt8]]) raises:
        """Compile in O(1+patterns+total bytes) for a fixed alphabet.

        Allow empty input, duplicates and empty patterns. Retain O(1+
        states+patterns) space. Reject unrepresentable state storage.
        """
        comptime limit = Int.max // size_of[_State]()
        var nodes = List[_State](capacity=1)
        nodes.append(_State(0, -1, -1, 0, 0, -1, List[Int]()))
        for id in range(len(patterns)):
            var node = 0
            for byte in patterns[id]:
                var child = _child(nodes, node, byte)
                if child == -1:
                    if len(nodes) == limit:
                        raise Error("Aho-Corasick state storage overflow")
                    if len(nodes) == nodes.capacity():
                        nodes.reserve(min(limit, 2 * len(nodes)))
                    child = len(nodes)
                    var next = _State(
                        byte,
                        -1,
                        nodes[node].child,
                        nodes[node].depth + 1,
                        0,
                        -1,
                        List[Int](),
                    )
                    nodes.append(next^)
                    nodes[node].child = child
                node = child
            nodes[node].ids.append(id)
        _build_links(nodes)
        self._machine = ArcPointer(_Machine(nodes^, len(patterns)))

    def __len__(self) -> Int:
        """Count input patterns including duplicates, zero if none. O(1)."""
        return self._machine.ptr()[].patterns

    def scanner(self) -> AhoScanner:
        """Create an independent stream sharing this machine in O(1)."""
        return AhoScanner(self)

    def find_all(self, text: List[UInt8]) raises -> List[PatternMatch]:
        """Borrow a List and scan once as for Span. Include empty matches."""
        return self.find_all(Span(text))

    def find_all(self, text: ImmSpan[UInt8, _]) raises -> List[PatternMatch]:
        """Return all matches, including boundary zero, as one fresh feed.

        O(1+bytes+matches) time, constant space plus detached output.
        Raise if output storage is unrepresentable.
        """
        var s = self.scanner()
        return s.feed(text)
