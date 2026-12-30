"""An owning, one-to-one relation with independently hashed sides."""

from std.sys import size_of
from .hash_map import _default_hash


enum BiMapInsert(Equatable, ImplicitlyCopyable, Writable):
    """Only inserted changes the relation. Conflicts leave both sides intact."""

    case inserted
    case same_pair
    case left_conflict
    case right_conflict
    case cross_conflict

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


def _hash[K: Movable](key: K) -> UInt64:
    comptime assert conforms_to(K, Hashable), "supply a hash for this side"
    return _default_hash[K](key)


def _equal[K: Movable](a: K, b: K) -> Bool:
    comptime assert conforms_to(K, Equatable), "supply equality for this side"
    return a == b


@fieldwise_init
struct _Pair[L: Movable & Deinitable, R: Movable & Deinitable](
    Copyable where conforms_to(L, Copyable) and conforms_to(R, Copyable),
    Movable,
):
    var left: Self.L
    var right: Self.R

    def into_pair(deinit self) -> Tuple[Self.L, Self.R]:
        return self.left^, self.right^


struct _Chains(Copyable, Movable):
    # A head per bucket and one next link per dense position. Only links
    # at live positions are followed. -1 ends a chain. No pointers escape.
    var heads: List[Int]
    var links: List[Int]

    def __init__(out self, capacity: Int):
        self.heads = List[Int](length=capacity, fill=-1)
        self.links = List[Int](length=capacity, fill=-1)

    def _bucket(self, code: UInt64) -> Int:
        return Int(code & UInt64(len(self.heads) - 1))

    def first(self, code: UInt64) -> Int:
        if len(self.heads) == 0:
            return -1
        return self.heads[self._bucket(code)]

    def link(mut self, code: UInt64, i: Int):
        var bucket = self._bucket(code)
        self.links[i] = self.heads[bucket]
        self.heads[bucket] = i

    def _redirect(mut self, code: UInt64, i: Int, replacement: Int):
        # Precondition: i is live in this bucket. Change its one incoming
        # edge, either the bucket head or its predecessor's next link.
        var bucket = self._bucket(code)
        var previous = self.heads[bucket]
        if previous == i:
            self.heads[bucket] = replacement
            return
        while self.links[previous] != i:
            previous = self.links[previous]
        self.links[previous] = replacement

    def unlink(mut self, code: UInt64, i: Int):
        self._redirect(code, i, self.links[i])

    def rekey(mut self, i: Int, old: UInt64, new: UInt64):
        if self._bucket(old) != self._bucket(new):
            self.unlink(old, i)
            self.link(new, i)

    def relocate(mut self, code: UInt64, last: Int, hole: Int):
        self._redirect(code, last, hole)
        self.links[hole] = self.links[last]


struct BiMap[
    L: Movable & Deinitable,
    R: Movable & Deinitable,
    hash_left: def(L) thin -> UInt64 = _hash[L],
    hash_right: def(R) thin -> UInt64 = _hash[R],
    equal_left: def(L, L) thin -> Bool = _equal[L],
    equal_right: def(R, R) thin -> Bool = _equal[R],
](
    Copyable where conforms_to(L, Copyable) and conforms_to(R, Copyable),
    Movable,
    Sized,
):
    """Own each pair once, with independent equivalence and hash functions.

    Each equality must be a stable equivalence with equal hashes for equal
    keys. Never mutate keys through aliases. End borrows before mutation,
    transfer or destruction. O(n+1) space. Expected bounds assume constant
    key costs and well-distributed low hash bits on each side.
    """

    comptime _Row = _Pair[Self.L, Self.R]

    var _pairs: List[Self._Row]
    var _left: _Chains
    var _right: _Chains

    def __init__(out self):
        """Create an empty relation in O(1)."""
        self._pairs = List[Self._Row]()
        self._left = _Chains(0)
        self._right = _Chains(0)

    def __len__(self) -> Int:
        """Return the number of live pairs in O(1), zero when empty."""
        return len(self._pairs)

    def _find_left(self, key: Self.L) -> Tuple[Int, UInt64]:
        var code = Self.hash_left(key)
        var i = self._left.first(code)
        while i >= 0:
            if Self.equal_left(self._pairs[i].left, key):
                return i, code
            i = self._left.links[i]
        return -1, code

    def _find_right(self, key: Self.R) -> Tuple[Int, UInt64]:
        var code = Self.hash_right(key)
        var i = self._right.first(code)
        while i >= 0:
            if Self.equal_right(self._pairs[i].right, key):
                return i, code
            i = self._right.links[i]
        return -1, code

    def contains_left(self, key: Self.L) -> Bool:
        """Test the left side in expected O(1), False on empty."""
        return self._find_left(key)[0] >= 0

    def contains_right(self, key: Self.R) -> Bool:
        """Test the right side in expected O(1), False on empty."""
        return self._find_right(key)[0] >= 0

    def right_for(
        self, left: Self.L
    ) raises -> ref[self._pairs[0].right] Self.R:
        """Borrow the right partner read-only in expected O(1). A miss raises.
        """
        var i, _ = self._find_left(left)
        if i < 0:
            raise Error("left key not found")
        return self._pairs[i].right

    def left_for(self, right: Self.R) raises -> ref[self._pairs[0].left] Self.L:
        """Borrow the left partner read-only in expected O(1). A miss raises."""
        var i, _ = self._find_right(right)
        if i < 0:
            raise Error("right key not found")
        return self._pairs[i].left

    def _resize(mut self, capacity: Int):
        var fresh = List[Self._Row](capacity=capacity)
        fresh.extend(self._pairs^)
        self._pairs = fresh^
        self._left = _Chains(capacity)
        self._right = _Chains(capacity)
        for i in range(len(self)):
            self._left.link(Self.hash_left(self._pairs[i].left), i)
            self._right.link(Self.hash_right(self._pairs[i].right), i)

    def insert(
        mut self, var left: Self.L, var right: Self.R
    ) raises -> BiMapInsert:
        """Consume both keys and distinguish all five outcomes.

        Expected amortized O(1). Conflicts and checked size errors leave
        both views unchanged. Only representational overflow raises.
        """
        var l, left_code = self._find_left(left)
        var r, right_code = self._find_right(right)
        if l >= 0:
            if l == r:
                return .same_pair
            if r >= 0:
                return .cross_conflict
            return .left_conflict
        if r >= 0:
            return .right_conflict
        self._make_space()
        self._append(Self._Row(left^, right^), left_code, right_code)
        return .inserted

    def _make_space(mut self) raises:
        var n = len(self)
        if n == self._pairs.capacity():
            comptime MAX_INT = (1 << (size_of[Int]() * 8 - 1)) - 1
            comptime LIMIT = MAX_INT // max(
                size_of[Int](), size_of[Self._Row]()
            )
            if n > LIMIT // 2 or LIMIT < 8:
                raise Error("BiMap capacity exhausted")
            self._resize(max(8, 2 * n))

    def _append(
        mut self, var row: Self._Row, left_code: UInt64, right_code: UInt64
    ):
        # The caller established capacity and uniqueness on both sides.
        var n = len(self)
        self._pairs.append(row^)
        self._left.link(left_code, n)
        self._right.link(right_code, n)

    def replace_left(mut self, old: Self.L, var new: Self.L) -> Bool:
        """Consume new and rename old on the left in expected O(1).

        Missing old or conflict with another pair returns False unchanged.
        """
        var i, old_code = self._find_left(old)
        if i < 0:
            return False
        var target, new_code = self._find_left(new)
        if target >= 0 and target != i:
            return False
        self._left.rekey(i, old_code, new_code)
        self._pairs[i].left = new^
        return True

    def replace_right(mut self, old: Self.R, var new: Self.R) -> Bool:
        """Consume new and rename old on the right in expected O(1).

        Missing old or conflict with another pair returns False unchanged.
        """
        var i, old_code = self._find_right(old)
        if i < 0:
            return False
        var target, new_code = self._find_right(new)
        if target >= 0 and target != i:
            return False
        self._right.rekey(i, old_code, new_code)
        self._pairs[i].right = new^
        return True

    def replace_pair(
        mut self, old_left: Self.L, var new_left: Self.L, var new_right: Self.R
    ) -> Bool:
        """Consume and install both representatives of a row by left key.

        Empty, absent or conflicting returns False with no edit. End
        borrows first. Expected O(1), worst O(n+1), O(1) scratch.
        """
        var i, old_l = self._find_left(old_left)
        if i < 0:
            return False
        var l, left_code = self._find_left(new_left)
        if l >= 0 and l != i:
            return False
        var r, right_code = self._find_right(new_right)
        if r >= 0 and r != i:
            return False
        var old_r = Self.hash_right(self._pairs[i].right)
        self._left.rekey(i, old_l, left_code)
        self._right.rekey(i, old_r, right_code)
        self._pairs[i] = Self._Row(new_left^, new_right^)
        return True

    def swap_partners(mut self, a: Self.L, b: Self.L) -> Bool:
        """Exchange stored right keys, returning False if either left is absent.

        End borrows first. Equal present probes succeed unchanged, empty
        maps fail. Expected O(1), worst O(n+1), O(1) scratch.
        """
        var first, _ = self._find_left(a)
        if first < 0:
            return False
        var second, _ = self._find_left(b)
        if second < 0:
            return False
        if first == second:
            return True
        var i = min(first, second)
        var j = max(first, second)
        var x = Self.hash_right(self._pairs[i].right)
        var y = Self.hash_right(self._pairs[j].right)
        self._right.rekey(i, x, y)
        self._right.rekey(j, y, x)

        # Hold j outside the List. i < j is live even after the pop.
        var partner = self._pairs.pop()
        var displaced = j < len(self)
        if displaced:
            swap(self._pairs[j], partner)
        swap(self._pairs[i].right, partner.right)
        if displaced:
            swap(self._pairs[j], partner)
        self._pairs.append(partner^)
        return True

    def _extract(
        mut self, i: Int, left_code: UInt64, right_code: UInt64
    ) -> Self._Row:
        # Unlink first, even when the last pair is adjacent in either chain.
        self._left.unlink(left_code, i)
        self._right.unlink(right_code, i)
        var last = self._pairs.pop()
        var n = len(self)
        if i < n:
            self._left.relocate(Self.hash_left(last.left), n, i)
            self._right.relocate(Self.hash_right(last.right), n, i)
            swap(self._pairs[i], last)
        var capacity = self._pairs.capacity()
        if capacity > 8 and n <= capacity // 4:
            self._resize(capacity // 2)
        return last^

    def extract_left(mut self, key: Self.L) -> Optional[Tuple[Self.L, Self.R]]:
        """Transfer the stored pair by left key or return None on a miss.

        End map borrows first. Empty maps miss. The result owns both
        original representatives. Expected amortized O(1), worst O(n+1).
        """
        var i, code = self._find_left(key)
        if i < 0:
            return None
        return self._extract(
            i, code, Self.hash_right(self._pairs[i].right)
        ).into_pair()

    def extract_right(mut self, key: Self.R) -> Optional[Tuple[Self.L, Self.R]]:
        """Transfer the stored pair by right key, still in left-right order.

        Same misses, invalidation and bounds as extract_left.
        """
        var i, code = self._find_right(key)
        if i < 0:
            return None
        return self._extract(
            i, Self.hash_left(self._pairs[i].left), code
        ).into_pair()

    def remove_left(mut self, key: Self.L) -> Bool:
        """Drop a pair by left key. Expected amortized O(1), False on miss."""
        var i, code = self._find_left(key)
        if i < 0:
            return False
        _ = self._extract(i, code, Self.hash_right(self._pairs[i].right))
        return True

    def remove_right(mut self, key: Self.R) -> Bool:
        """Drop a pair by right key. Expected amortized O(1), False on miss."""
        var i, code = self._find_right(key)
        if i < 0:
            return False
        _ = self._extract(i, Self.hash_left(self._pairs[i].left), code)
        return True

    def merge(mut self, mut source: Self) raises -> Int:
        """Move disjoint pairs, retaining conflicts. Empty source returns zero.

        End borrows on both maps. Capacity failure preserves the current
        pair and all prior transfers. Expected amortized O(s+1), worst
        O(1+s*(s+d+1)) for source size s and destination size d.
        """
        var count = 0
        # A relocated tail was already examined and rejected.
        for i in range(len(source) - 1, -1, -1):
            var l, left_code = self._find_left(source._pairs[i].left)
            if l >= 0:
                continue
            var r, right_code = self._find_right(source._pairs[i].right)
            if r >= 0:
                continue
            self._make_space()
            self._append(
                source._extract(i, left_code, right_code), left_code, right_code
            )
            count += 1
        return count

    def clear(mut self):
        """Destroy every pair and release storage in O(n+1), empty allowed."""
        self = Self()
