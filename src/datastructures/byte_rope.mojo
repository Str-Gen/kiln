"""Persistent AVL byte sequences. See docs/blue1/byte_rope.md."""

from std.collections import ImmSpan
from std.memory import ArcPointer

comptime _LIMIT = 128


@fieldwise_init
struct _Chunk(Movable):
    var size: Int
    var height: Int
    var data: List[UInt8]
    var left: Optional[ArcPointer[Self]]
    var right: Optional[ArcPointer[Self]]


comptime _Link = ArcPointer[_Chunk]


def _leaf(data: ImmSpan[UInt8, _]) -> _Link:
    var values = List[UInt8](capacity=len(data))
    values.extend(data)
    return _Link(_Chunk(len(data), 1, values^, None, None))


def _branch(a: _Link, b: _Link) -> _Link:
    ref l = a.ptr()[]
    ref r = b.ptr()[]
    return _Link(
        _Chunk(
            l.size + r.size,
            1 + max(l.height, r.height),
            List[UInt8](capacity=0),
            a.copy(),
            b.copy(),
        )
    )


def _balance(a: _Link, b: _Link) -> _Link:
    # AVL children, at most two levels apart. All rotations preserve order.
    ref l = a.ptr()[]
    ref r = b.ptr()[]
    if l.height > r.height + 1:
        ref x = l.left.value()
        ref y = l.right.value()
        ref middle = y.ptr()[]
        if x.ptr()[].height >= middle.height:
            return _branch(x, _branch(y, b))
        return _branch(
            _branch(x, middle.left.value()), _branch(middle.right.value(), b)
        )
    if r.height > l.height + 1:
        ref x = r.left.value()
        ref y = r.right.value()
        ref middle = x.ptr()[]
        if y.ptr()[].height >= middle.height:
            return _branch(_branch(a, x), y)
        return _branch(
            _branch(a, middle.left.value()), _branch(middle.right.value(), y)
        )
    return _branch(a, b)


def _join(a: _Link, b: _Link) -> _Link:
    ref l = a.ptr()[]
    ref r = b.ptr()[]
    if l.height > r.height + 1:
        return _balance(l.left.value(), _join(l.right.value(), b))
    if r.height > l.height + 1:
        return _balance(_join(a, r.left.value()), r.right.value())
    if l.height == 1 and r.height == 1 and l.size + r.size <= _LIMIT:
        var bytes = List[UInt8](capacity=l.size + r.size)
        bytes.extend(Span(l.data))
        bytes.extend(Span(r.data))
        return _Link(_Chunk(l.size + r.size, 1, bytes^, None, None))
    return _branch(a, b)


def _build(data: ImmSpan[UInt8, _]) -> _Link:
    if len(data) <= _LIMIT:
        return _leaf(data)
    # Halve the number of chunks. Only the last one may be short.
    var pieces = 1 + (len(data) - 1) // _LIMIT
    var mid = pieces // 2 * _LIMIT
    return _branch(_build(data[:mid]), _build(data[mid:]))


def _split(link: _Link, i: Int) -> Tuple[_Link, _Link]:
    # The cut is strictly interior, so neither result is empty.
    ref node = link.ptr()[]
    if node.height == 1:
        return _leaf(node.data[:i]), _leaf(node.data[i:])
    ref l = node.left.value()
    ref r = node.right.value()
    var m = l.ptr()[].size
    if i == m:
        return l.copy(), r.copy()
    if i < m:
        var prefix, tail = _split(l, i)
        return prefix^, _join(tail, r)
    var head, suffix = _split(r, i - m)
    return _join(l, head), suffix^


def _read(link: _Link, i: Int) -> UInt8:
    ref node = link.ptr()[]
    if node.height == 1:
        return node.data[i]
    ref l = node.left.value()
    var m = l.ptr()[].size
    if i < m:
        return _read(l, i)
    return _read(node.right.value(), i - m)


def _append_bytes(link: _Link, mut result: List[UInt8]):
    ref node = link.ptr()[]
    if node.height == 1:
        result.extend(Span(node.data))
    else:
        _append_bytes(node.left.value(), result)
        _append_bytes(node.right.value(), result)


struct ByteRope(Copyable, Movable, Sized):
    """Immutable bytes in AVL order. Share snapshots in O(1).

    New branches and leaves are owned by their roots. Releasing a root
    costs O(1 + newly unreferenced nodes). All bounds assume fixed
    chunks of at most 128 bytes and a representable total length.
    """

    var _root: Optional[_Link]

    def __init__(out self):
        """Create an empty rope in O(1)."""
        self._root = None

    def __init__(out self, values: List[UInt8]):
        """Copy the live bytes in O(n+1) time and space. Empty is valid."""
        self = Self(Span(values))

    def __init__(out self, values: ImmSpan[UInt8, _]):
        """Snapshot in O(n+1) time and space, O(log(n+2)) stack. Allow empty."""
        self = Self()
        if len(values):
            self._root = _build(values)

    @staticmethod
    def _wrap(var link: _Link) -> Self:
        var result = Self()
        result._root = link^
        return result^

    def __len__(self) -> Int:
        """Return the logical length, zero for empty, in O(1)."""
        if self._root:
            return self._root.value().ptr()[].size
        return 0

    def get(self, i: Int) raises -> UInt8:
        """Copy byte i in O(log(n+1)) time and stack. Require 0 <= i < n."""
        if i < 0 or i >= len(self):
            raise Error("invalid rope index")
        return _read(self._root.value(), i)

    def to_list(self) -> List[UInt8]:
        """Flatten to n independent bytes, possibly empty. O(n+1) time and space.
        """
        var result = List[UInt8](capacity=len(self))
        if self._root:
            _append_bytes(self._root.value(), result)
        return result^

    def concat(self, other: Self) raises -> Self:
        """Return this then other. Empty is identity. Reject length overflow.

        Share unchanged subtrees. O(1 + height difference) time and space.
        """
        if not self._root:
            return other.copy()
        if not other._root:
            return self.copy()
        if len(other) > Int.max - len(self):
            raise Error("rope length overflow")
        return Self._wrap(_join(self._root.value(), other._root.value()))

    def split(self, i: Int) raises -> Tuple[Self, Self]:
        """Return [0,i) and [i,n), sharing unchanged subtrees.

        Require 0 <= i <= n. Empty sides allowed. O(log(n+2)) time and space.
        """
        if i < 0 or i > len(self):
            raise Error("invalid rope split")
        if i == 0:
            return Self(), self.copy()
        if i == len(self):
            return self.copy(), Self()
        var a, b = _split(self._root.value(), i)
        return Self._wrap(a^), Self._wrap(b^)

    def replace(self, a: Int, b: Int, other: Self) raises -> Self:
        """Substitute other for [a,b). Require 0 <= a <= b <= n.

        Allow empty inputs. Reject length overflow. Return a shared
        snapshot in O(log(max(n,len(other))+2)) time and space.
        """
        if a < 0 or b < a or b > len(self):
            raise Error("invalid rope range")
        if len(other) > Int.max - (len(self) - (b - a)):
            raise Error("rope length overflow")
        if a == b and not len(other):
            return self.copy()
        var prefix, tail = self.split(a)
        var removed, suffix = tail.split(b - a)
        _ = removed^
        return prefix.concat(other).concat(suffix)
