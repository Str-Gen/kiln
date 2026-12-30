"""Scalar compressed UInt32 sets. See docs/roaring-bitmap.md."""

from std.bit import bit_width, count_trailing_zeros, pop_count


struct _RoaringContainer(Copyable, Movable):
    var key: UInt16
    var values: List[UInt16]
    var words: List[UInt64]
    var count: Int

    def __init__(out self, key: UInt16):
        self.key = key
        self.values = List[UInt16]()
        self.words = List[UInt64]()
        self.count = 0

    def _bound(self, value: UInt16) -> Int:
        var lo = 0
        var hi = len(self.values)
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if self.values[mid] < value:
                lo = mid + 1
            else:
                hi = mid
        return lo

    def contains(self, value: UInt16) -> Bool:
        if len(self.words):
            return (
                self.words[Int(value) // 64]
                & (UInt64(1) << UInt64(Int(value) % 64))
            ) != 0
        var i = self._bound(value)
        return i < len(self.values) and self.values[i] == value

    def rank(self, value: UInt16) -> Int:
        """Count members less than value."""
        if not len(self.words):
            return self._bound(value)
        var i = Int(value) // 64
        var below = (UInt64(1) << UInt64(Int(value) % 64)) - 1
        var total = Int(pop_count(self.words[i] & below))
        for j in range(i):
            total += Int(pop_count(self.words[j]))
        return total

    def select(self, var k: Int) -> UInt16:
        """Return the member of zero-based rank k < count."""
        if not len(self.words):
            return self.values[k]
        var i = 0
        while True:
            var here = Int(pop_count(self.words[i]))
            if k < here:
                break
            k -= here
            i += 1
        var word = self.words[i]
        for _ in range(k):
            word &= word - 1
        return UInt16(i * 64 + Int(count_trailing_zeros(word)))

    def at_least(self, value: UInt16) -> Optional[UInt16]:
        """Return the least member not less than value."""
        if not len(self.words):
            var at = self._bound(value)
            if at == len(self.values):
                return None
            return self.values[at]
        var i = Int(value) // 64
        var word = self.words[i] & (~UInt64(0) << UInt64(Int(value) % 64))
        while not word:
            i += 1
            if i == 1024:
                return None
            word = self.words[i]
        return UInt16(i * 64 + Int(count_trailing_zeros(word)))

    def at_most(self, value: UInt16) -> Optional[UInt16]:
        """Return the greatest member not greater than value."""
        if not len(self.words):
            var at = self._bound(value)
            if at < len(self.values) and self.values[at] == value:
                return value
            if not at:
                return None
            return self.values[at - 1]
        var i = Int(value) // 64
        var word = self.words[i] & (~UInt64(0) >> UInt64(63 - Int(value) % 64))
        while not word:
            if not i:
                return None
            i -= 1
            word = self.words[i]
        return UInt16(i * 64 + Int(bit_width(word)) - 1)

    def _promote(mut self):
        self.words = List[UInt64](length=1024, fill=UInt64(0))
        for value in self.values:
            self.words[Int(value) // 64] |= UInt64(1) << UInt64(Int(value) % 64)
        self.values = List[UInt16]()

    def _normalize(mut self):
        if len(self.words) and self.count <= 4096:
            self.values = List[UInt16](capacity=self.count)
            for i in range(1024):
                var word = self.words[i]
                while word != 0:
                    self.values.append(
                        UInt16(i * 64 + Int(count_trailing_zeros(word)))
                    )
                    word &= word - 1
            self.words = List[UInt64]()
        elif not len(self.words) and self.count > 4096:
            self._promote()

    def insert(mut self, value: UInt16) -> Bool:
        if len(self.words):
            var i = Int(value) // 64
            var mask = UInt64(1) << UInt64(Int(value) % 64)
            if self.words[i] & mask:
                return False
            self.words[i] |= mask
        else:
            var i = self._bound(value)
            if i < len(self.values) and self.values[i] == value:
                return False
            self.values.insert(i, value)
        self.count += 1
        self._normalize()
        return True

    def remove(mut self, value: UInt16) -> Bool:
        if len(self.words):
            var i = Int(value) // 64
            var mask = UInt64(1) << UInt64(Int(value) % 64)
            if not (self.words[i] & mask):
                return False
            self.words[i] &= ~mask
        else:
            var i = self._bound(value)
            if i == len(self.values) or self.values[i] != value:
                return False
            _ = self.values.pop(i)
        self.count -= 1
        self._normalize()
        return True

    def combine(self, other: Self, is_union: Bool) -> Self:
        var result = Self(self.key)
        if len(self.words) and len(other.words):
            result.words = List[UInt64](capacity=1024)
            for i in range(1024):
                var word = self.words[i] & other.words[i]
                if is_union:
                    word = self.words[i] | other.words[i]
                result.words.append(word)
                result.count += Int(pop_count(word))
        elif len(self.words) or len(other.words):
            # Canonicalize mixed operands: bitmap on the left.
            if not len(self.words):
                return other.combine(self, is_union)
            if is_union:
                result = self.copy()
                for value in other.values:
                    _ = result.insert(value)
            else:
                for value in other.values:
                    if self.contains(value):
                        result.values.append(value)
                result.count = len(result.values)
        else:
            var i = 0
            var j = 0
            while i < len(self.values) and j < len(other.values):
                var left = self.values[i]
                var right = other.values[j]
                if left == right:
                    result.values.append(left)
                    i += 1
                    j += 1
                elif left < right:
                    if is_union:
                        result.values.append(left)
                    i += 1
                else:
                    if is_union:
                        result.values.append(right)
                    j += 1
            if is_union:
                while i < len(self.values):
                    result.values.append(self.values[i])
                    i += 1
                while j < len(other.values):
                    result.values.append(other.values[j])
                    j += 1
            result.count = len(result.values)
        result._normalize()
        return result^


struct RoaringBitmap(Copyable, Movable, Sized):
    """Own a compressed set over the full UInt32 domain.

    Sorted high-16 keys select sorted UInt16 arrays (<=4096 members) or
    1024-word bitmaps (>4096). Empty containers are omitted. Scalar baseline;
    no run containers or serialization compatibility. All arguments are values,
    copies/snapshots are independent, and no references escape. See the
    contract for bounds including retained List capacities and conversions.
    """

    var _containers: List[_RoaringContainer]
    var _count: Int

    def __init__(out self):
        """Create an empty set in O(1)."""
        self._containers = List[_RoaringContainer]()
        self._count = 0

    def __len__(self) -> Int:
        """Return cardinality in O(1); zero for empty."""
        return self._count

    def _bound(self, key: UInt16) -> Int:
        var lo = 0
        var hi = len(self._containers)
        while lo < hi:
            var mid = lo + (hi - lo) // 2
            if self._containers[mid].key < key:
                lo = mid + 1
            else:
                hi = mid
        return lo

    def __contains__(self, value: UInt32) -> Bool:
        """Membership in O(log(k+1)+log(a+1)); False for empty.

        Every UInt32 is valid. Bitmap local lookup takes O(1) instead of
        O(log(a+1)); k is container count, a is local array size.
        """
        var key = UInt16(value >> 16)
        var i = self._bound(key)
        return (
            i < len(self._containers)
            and self._containers[i].key == key
            and self._containers[i].contains(UInt16(value))
        )

    def search(self, value: UInt32) -> Bool:
        """Test membership. Textbook name for `in`."""
        return value in self

    def minimum(self) raises -> UInt32:
        """Return the least member. Raise if empty.

        O(1) in an array container, at most 1024 word reads in a bitmap.
        """
        if not self._count:
            raise Error("minimum of an empty bitmap")
        return self._first_in(0)

    def maximum(self) raises -> UInt32:
        """Return the greatest member. Raise if empty.

        O(log(a+1)) in an array container of a members, at most 1024 word
        reads in a bitmap.
        """
        if not self._count:
            raise Error("maximum of an empty bitmap")
        return self._last_in(len(self._containers) - 1)

    def _first_in(self, i: Int) -> UInt32:
        # Containers are never empty.
        ref c = self._containers[i]
        return (UInt32(c.key) << 16) | UInt32(c.at_least(0).value())

    def _last_in(self, i: Int) -> UInt32:
        ref c = self._containers[i]
        return (UInt32(c.key) << 16) | UInt32(c.at_most(UInt16.max).value())

    def successor(self, value: UInt32) -> Optional[UInt32]:
        """Return the least member greater than value, which may be absent.

        None if there is none. O(log(k+1)) for k containers, plus
        O(log(a+1)) in an array or at most 1024 word reads in a bitmap.
        """
        if value == UInt32.max:
            return None
        var target = value + 1
        var key = UInt16(target >> 16)
        var i = self._bound(key)
        if i < len(self._containers) and self._containers[i].key == key:
            if case .some(low) = self._containers[i].at_least(UInt16(target)):
                return (UInt32(key) << 16) | UInt32(low)
            i += 1
        if i == len(self._containers):
            return None
        return self._first_in(i)

    def predecessor(self, value: UInt32) -> Optional[UInt32]:
        """Return the greatest member less than value, which may be absent.

        None if there is none. Same bounds as successor.
        """
        if value == 0:
            return None
        var target = value - 1
        var key = UInt16(target >> 16)
        var i = self._bound(key)
        if i < len(self._containers) and self._containers[i].key == key:
            if case .some(low) = self._containers[i].at_most(UInt16(target)):
                return (UInt32(key) << 16) | UInt32(low)
        if not i:
            return None
        return self._last_in(i - 1)

    def rank(self, value: UInt32) -> Int:
        """Count members strictly less than value, which may be absent.

        Zero when empty. O(k+1) over the container counts, plus
        O(log(a+1)) in an array or at most 1024 word reads in a bitmap.
        """
        var key = UInt16(value >> 16)
        var end = self._bound(key)
        var total = 0
        for i in range(end):
            total += self._containers[i].count
        if end < len(self._containers) and self._containers[end].key == key:
            total += self._containers[end].rank(UInt16(value))
        return total

    def select(self, var k: Int) raises -> UInt32:
        """Return the member of zero-based rank k, so rank(select(k)) == k.

        Raise if k < 0 or k >= len(self). O(k'+1) over k' containers, plus
        O(1) in an array or at most 1024 word reads in a bitmap.
        """
        if k < 0 or k >= self._count:
            raise Error("selection index out of range")
        var i = 0
        while k >= self._containers[i].count:
            k -= self._containers[i].count
            i += 1
        ref c = self._containers[i]
        return (UInt32(c.key) << 16) | UInt32(c.select(k))

    def insert(mut self, value: UInt32) -> Bool:
        """Insert value; True if new, False for duplicates (no mutation).

        O(log(k+1)+a+1) in an existing array, O(log(k+1)) in a bitmap;
        promotion adds O(1024+a). A new container costs O(k+1) shifts/growth.
        Empty insertion succeeds. Allocator costs excluded.
        """
        var key = UInt16(value >> 16)
        var i = self._bound(key)
        if i == len(self._containers) or self._containers[i].key != key:
            self._containers.insert(i, _RoaringContainer(key))
        var added = self._containers[i].insert(UInt16(value))
        self._count += Int(added)
        return added

    def remove(mut self, value: UInt32) -> Bool:
        """Remove value; True if present, False for absent/empty.

        Same local search/shift bounds as insert; demotion adds O(1024+a).
        Removing the last local member costs O(k) directory shifts.
        Retain array/directory capacity; release inactive representation.
        """
        var key = UInt16(value >> 16)
        var i = self._bound(key)
        if i == len(self._containers) or self._containers[i].key != key:
            return False
        var removed = self._containers[i].remove(UInt16(value))
        self._count -= Int(removed)
        if self._containers[i].count == 0:
            _ = self._containers.pop(i)
        return removed

    def delete(mut self, value: UInt32) -> Bool:
        """Remove a value if present. Textbook name for remove."""
        return self.remove(value)

    def _append(mut self, var container: _RoaringContainer):
        if container.count:
            self._count += container.count
            self._containers.append(container^)

    def _combine(self, other: Self, is_union: Bool) -> Self:
        var result = Self()
        var i = 0
        var j = 0
        while i < len(self._containers) and j < len(other._containers):
            var left = self._containers[i].key
            var right = other._containers[j].key
            if left == right:
                result._append(
                    self._containers[i].combine(other._containers[j], is_union)
                )
                i += 1
                j += 1
            elif left < right:
                if is_union:
                    result._append(self._containers[i].copy())
                i += 1
            else:
                if is_union:
                    result._append(other._containers[j].copy())
                j += 1
        if is_union:
            while i < len(self._containers):
                result._append(self._containers[i].copy())
                i += 1
            while j < len(other._containers):
                result._append(other._containers[j].copy())
                j += 1
        return result^

    def union(self, other: Self) -> Self:
        """Return independent union; inputs may alias and remain unchanged.

        Empty is identity. O(k+l+P+Q+1) time/output-space upper bound,
        where P,Q include input payload capacities; see pair-specific bounds.
        """
        return self._combine(other, True)

    def intersection(self, other: Self) -> Self:
        """Return independent intersection; inputs may alias, unchanged.

        Empty is absorbing. O(k+l+P+Q+1) time/output-space upper bound;
        only matching containers are examined. See pair-specific bounds.
        """
        return self._combine(other, False)

    def __or__(self, other: Self) -> Self:
        """Independent union; same contract/bounds as union()."""
        return self.union(other)

    def __and__(self, other: Self) -> Self:
        """Independent intersection; same contract/bounds as intersection()."""
        return self.intersection(other)

    def to_list(self) -> List[UInt32]:
        """Return ascending owned IDs; empty list if empty.

        O(k+n+1024*b+1) time, O(n+1) output space for b bitmap containers.
        """
        var result = List[UInt32](capacity=self._count)
        for container in self._containers:
            var high = UInt32(container.key) << 16
            if len(container.words):
                for i in range(1024):
                    var word = container.words[i]
                    while word != 0:
                        result.append(
                            high
                            | UInt32(i * 64 + Int(count_trailing_zeros(word)))
                        )
                        word &= word - 1
            else:
                for value in container.values:
                    result.append(high | UInt32(value))
        return result^

    def clear(mut self):
        """Release all storage; O(k+1) destruction work, empty is a no-op."""
        self._containers = List[_RoaringContainer]()
        self._count = 0
