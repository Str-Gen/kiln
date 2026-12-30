"""Indexed byte runs over two immutable prefixes. See docs/blue1/piece_table.md."""

from std.collections import ImmSpan
from std.sys import size_of


@fieldwise_init
struct _Piece(ImplicitlyCopyable, Movable):
    """One run and an AVL node ordered by document position. -1 is no child."""

    var offset: Int
    var length: Int
    # Bytes and pieces in the subtree rooted here.
    var size: Int
    var count: Int
    var left: Int
    var right: Int
    var height: Int32
    var added: Bool


def _leaf(added: Bool, offset: Int, length: Int) -> _Piece:
    return _Piece(offset, length, length, 1, -1, -1, 1, added)


struct PieceTable(Copyable, Movable, Sized):
    """Own original bytes, all additions and p ordered pieces.

    All edits check positions and storage arithmetic before changing state.
    Retain O(1+original+additions+p) space. Independent copying has that
    same cost. Deleted bytes stay in their respective backing stores.
    The pieces form an AVL tree by document position, augmented with the
    byte length of every subtree.
    """

    var _original: List[UInt8]
    var _added: List[UInt8]
    # Tree nodes, including those dropped since the last _compact.
    var _pieces: List[_Piece]
    var _root: Int

    def __init__(out self):
        """Create an empty document in O(1)."""
        self._original = List[UInt8]()
        self._added = List[UInt8]()
        self._pieces = List[_Piece]()
        self._root = -1

    def __init__(out self, values: List[UInt8]):
        """Copy the original bytes, possibly empty. O(n+1) time and storage."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[UInt8, _]):
        """Snapshot a borrowed range in O(n+1) time and space. Empty is valid.
        """
        self = Self()
        self._original.extend(values)
        if len(values):
            self._root = self._new(False, 0, len(values))

    def __len__(self) -> Int:
        """Return the logical length, zero when empty, in O(1)."""
        return self._size(self._root)

    def original_size(self) -> Int:
        """Return the original byte count, possibly zero. O(1)."""
        return len(self._original)

    def added_size(self) -> Int:
        """Return all bytes ever inserted, possibly zero. O(1)."""
        return len(self._added)

    def piece_count(self) -> Int:
        """Return the number of current runs, zero when empty. O(1)."""
        return self._count(self._root)

    def _size(self, t: Int) -> Int:
        return self._pieces[t].size if t >= 0 else 0

    def _count(self, t: Int) -> Int:
        return self._pieces[t].count if t >= 0 else 0

    def _height(self, t: Int) -> Int32:
        return self._pieces[t].height if t >= 0 else 0

    def _new(mut self, added: Bool, offset: Int, length: Int) -> Int:
        self._pieces.append(_leaf(added, offset, length))
        return len(self._pieces) - 1

    def _set(mut self, t: Int, left: Int, right: Int):
        """Install both children of t and refresh its aggregates."""
        var size = self._size(left) + self._size(right)
        var count = self._count(left) + self._count(right)
        var height = max(self._height(left), self._height(right))
        ref node = self._pieces[t]
        node.left = left
        node.right = right
        node.size = size + node.length
        node.count = count + 1
        node.height = height + 1

    def _balance(mut self, t: Int) -> Int:
        """Refresh t, rotating if its child heights differ by two."""
        var l = self._pieces[t].left
        var r = self._pieces[t].right
        if self._height(l) > self._height(r) + 1:
            var outer = self._pieces[l].left
            var inner = self._pieces[l].right
            if self._height(outer) >= self._height(inner):
                self._set(t, inner, r)
                self._set(l, outer, t)
                return l
            var a = self._pieces[inner].left
            var b = self._pieces[inner].right
            self._set(l, outer, a)
            self._set(t, b, r)
            self._set(inner, l, t)
            return inner
        if self._height(r) > self._height(l) + 1:
            var inner = self._pieces[r].left
            var outer = self._pieces[r].right
            if self._height(outer) >= self._height(inner):
                self._set(t, l, inner)
                self._set(r, t, outer)
                return r
            var a = self._pieces[inner].left
            var b = self._pieces[inner].right
            self._set(t, l, a)
            self._set(r, b, outer)
            self._set(inner, t, r)
            return inner
        self._set(t, l, r)
        return t

    def _join(mut self, left: Int, middle: Int, right: Int) -> Int:
        """Concatenate around one node in O(1 + height difference)."""
        if self._height(left) > self._height(right) + 1:
            var child = self._join(self._pieces[left].right, middle, right)
            self._pieces[left].right = child
            return self._balance(left)
        if self._height(right) > self._height(left) + 1:
            var child = self._join(left, middle, self._pieces[right].left)
            self._pieces[right].left = child
            return self._balance(right)
        self._set(middle, left, right)
        return middle

    def _split(mut self, t: Int, i: Int) -> Tuple[Int, Int]:
        """Separate the first i bytes, cutting at most one piece.

        O(log(p+1)): the joins on the way up have telescoping costs.
        """
        if i <= 0 or t < 0:
            return -1, t
        if i >= self._pieces[t].size:
            return t, -1
        var node = self._pieces[t]
        var at = i - self._size(node.left)
        if at <= 0:
            var head, tail = self._split(node.left, i)
            return head, self._join(tail, t, node.right)
        if at >= node.length:
            var head, tail = self._split(node.right, at - node.length)
            return self._join(node.left, t, head), tail
        var rest = self._new(node.added, node.offset + at, node.length - at)
        self._pieces[t].length = at
        var head = self._join(node.left, t, -1)
        return head, self._join(-1, rest, node.right)

    def _pop_first(mut self, t: Int) -> Tuple[Int, Int]:
        """Detach the first node of a nonempty tree. Return it and the rest."""
        var left = self._pieces[t].left
        if left < 0:
            return t, self._pieces[t].right
        var first, rest = self._pop_first(left)
        self._pieces[t].left = rest
        return first, self._balance(t)

    def _concat(mut self, left: Int, right: Int) -> Int:
        if left < 0:
            return right
        if right < 0:
            return left
        var middle, rest = self._pop_first(right)
        return self._join(left, middle, rest)

    def _extends(self, t: Int, added: Bool, offset: Int) -> Bool:
        """Test whether the source range at offset continues the last piece."""
        if t < 0:
            return False
        var last = t
        while self._pieces[last].right >= 0:
            last = self._pieces[last].right
        ref node = self._pieces[last]
        return node.added == added and node.offset + node.length == offset

    def _extend_last(mut self, t: Int, k: Int):
        var i = t
        while True:
            ref node = self._pieces[i]
            node.size += k
            if node.right < 0:
                node.length += k
                return
            i = node.right

    def _order(self) -> List[Int]:
        """List the live nodes in document order in O(p+1) time and space."""
        var result = List[Int](capacity=self.piece_count())
        var path = List[Int]()
        var t = self._root
        while t >= 0 or len(path):
            while t >= 0:
                path.append(t)
                t = self._pieces[t].left
            var top = path.pop()
            result.append(top)
            t = self._pieces[top].right
        return result^

    def _build(mut self, lo: Int, hi: Int) -> Int:
        """Link nodes [lo,hi), already in document order, by halving."""
        if lo == hi:
            return -1
        var mid = lo + (hi - lo) // 2
        var left = self._build(lo, mid)
        var right = self._build(mid + 1, hi)
        self._set(mid, left, right)
        return mid

    def _compact(mut self):
        """Drop dead nodes once they outnumber the live ones.

        A rebuild costs O(dead nodes), and each edit creates at most three,
        so this adds amortized O(1) per edit.
        """
        var live = self.piece_count()
        if live and len(self._pieces) - live <= live + 64:
            return
        var fresh = List[_Piece](capacity=live)
        for i in self._order():
            fresh.append(self._pieces[i])
        self._pieces = fresh^
        self._root = self._build(0, live)

    def get(self, i: Int) raises -> UInt8:
        """Copy one byte at 0 <= i < len(self) in O(log(p+1)) time."""
        if i < 0 or i >= len(self):
            raise Error("invalid piece table index")
        var t = self._root
        var at = i
        while True:
            ref node = self._pieces[t]
            var before = self._size(node.left)
            if at < before:
                t = node.left
                continue
            at -= before
            if at < node.length:
                var source = node.offset + at
                if node.added:
                    return self._added[source]
                return self._original[source]
            at -= node.length
            t = node.right

    def to_list(self) -> List[UInt8]:
        """Copy n live bytes, possibly empty, in O(n+1) time and space."""
        var result = List[UInt8](capacity=len(self))
        for i in self._order():
            ref p = self._pieces[i]
            var end = p.offset + p.length
            if p.added:
                result.extend(self._added[p.offset : end])
            else:
                result.extend(self._original[p.offset : end])
        return result^

    def replace(mut self, a: Int, b: Int, values: List[UInt8]) raises:
        """Replace [a,b) by a copy of k bytes as for Span.

        O(log(p+1)+k) amortized.
        """
        self.replace(a, b, Span(values))

    def replace(mut self, a: Int, b: Int, values: ImmSpan[UInt8, _]) raises:
        """Copy k bytes in place of [a,b). Require 0 <= a <= b <= len(self).

        Empty replacement deletes. O(1+log(p+1)+k) amortized, however many
        pieces the range covers. O(1+p+k+A) worst time and extra space if
        the A previous additions move or dead descriptors are dropped.
        Reject unrepresentable source, output or descriptor sizes.
        """
        if a < 0 or b < a or b > len(self):
            raise Error("invalid piece table range")
        var k = len(values)
        if a == b and not k:
            return
        var added = len(self._added)
        if k > Int.max - added or k > Int.max - (len(self) - (b - a)):
            raise Error("piece table length overflow")
        # Two cuts and one new run create at most three descriptors.
        if len(self._pieces) > Int.max // size_of[_Piece]() - 3:
            raise Error("piece table storage overflow")
        if (
            added + k > self._added.capacity()
            and self._added.capacity() > Int.max // 2
        ):
            self._added.reserve(Int.max)
        self._added.extend(values)

        var prefix, rest = self._split(self._root, a)
        var _, suffix = self._split(rest, b - a)
        # Only the seam between prefix and suffix can need coalescing.
        if k:
            if self._extends(prefix, True, added):
                self._extend_last(prefix, k)
                self._root = self._concat(prefix, suffix)
            else:
                var run = self._new(True, added, k)
                self._root = self._join(prefix, run, suffix)
        elif prefix >= 0 and suffix >= 0:
            var first, others = self._pop_first(suffix)
            var node = self._pieces[first]
            if self._extends(prefix, node.added, node.offset):
                self._extend_last(prefix, node.length)
                self._root = self._concat(prefix, others)
            else:
                self._root = self._join(prefix, first, others)
        else:
            self._root = max(prefix, suffix)
        self._compact()

    def insert(mut self, i: Int, values: List[UInt8]) raises:
        """Copy k bytes at 0 <= i <= len(self). Allow empty.

        O(log(p+1)+k) amortized.
        """
        self.replace(i, i, Span(values))

    def insert(mut self, i: Int, values: ImmSpan[UInt8, _]) raises:
        """Copy k bytes at 0 <= i <= len(self). Same limits and cost as replace.
        """
        self.replace(i, i, values)

    def erase(mut self, a: Int, b: Int) raises:
        """Remove [a,b). Require 0 <= a <= b <= len(self). Empty is a no-op.

        O(log(p+1)) amortized, O(p+1) worst time and space. Retain all
        original and added bytes.
        """
        self.replace(a, b, List[UInt8]())
