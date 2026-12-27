"""Explicit interning factories with strong or weak retention."""
from std.memory import ArcPointer
from .hash_map import _default_hash


@fieldwise_init
struct Flyweight[T: Movable & Deinitable](Copyable, Equatable, Movable):
    """A strong, read-only handle to one canonical value.

    Copies share the entry. Moving or dropping the factory leaves
    handles valid. Copy and compare in O(1). Dropping the last owner
    also runs the value destructor.
    """

    comptime _Payload[owner: Origin] = owner._get_owned_interior["value"]
    var _entry: ArcPointer[Self.T]

    def value(self) -> ref[Self._Payload[origin_of(self)]] Self.T:
        """Borrow the canonical value immutably for this handle's lifetime."""
        # SAFETY: this handle retains a strong reference. Use an owned
        # interior origin so replacing the handle invalidates its borrows.
        # The pointer remains immutable even through a mutable handle.
        return self._entry.ptr().unsafe_origin_cast[
            Self._Payload[origin_of(self)]
        ]()[]

    def __eq__(self, other: Self) -> Bool:
        """Test shared identity. Separate factories never share entries."""
        return self._entry is other._entry


struct FlyweightFactory[
    T: Movable & Deinitable & Equatable & Hashable,
    tracked: Bool = False,
    hash_key: def(T) thin -> UInt64 = _default_hash[T],
](Movable, Sized):
    """Intern immutable values with stable equality and matching hashes.

    The default retains each unique entry for the factory lifetime.
    Tracked factories hold weak references only. The last handle drop
    destroys the value. Sweep dead metadata manually or on later inserts.
    Single-threaded factory access. Do not mutate keys through aliases
    or reenter the factory from hashing, equality or destruction.
    """

    comptime _Strong = ArcPointer[Self.T]
    comptime _Link = Self._Strong.WeakPointer if Self.tracked else Self._Strong
    comptime _Index = Dict[UInt64, List[Self._Link]]
    var _index: Self._Index
    var _entries: Int
    var _limit: Int

    def __init__(out self):
        """Start empty in O(1), without any process-wide state."""
        self._index = Self._Index()
        self._entries = 0
        self._limit = 32

    def entry_count(self) -> Int:
        """Return the number of indexed entries, including expired ones, in O(1).
        """
        return self._entries

    def __len__(self) -> Int:
        """Count live entries. O(1) retained, linear scan when tracked."""
        comptime if not Self.tracked:
            return self._entries
        else:
            var count = 0
            for bucket in self._index.values():
                for link in bucket:
                    count += Int(link.strong_count() != 0)
            return count

    def collect(mut self) -> Int:
        """Sweep expired weak entries, returning how many were removed.

        No effect in retained mode. Tracked mode takes expected linear
        time and temporary space in the index size. The handles of live
        entries keep their original identity, including through a move.
        """
        comptime if not Self.tracked:
            return 0
        else:
            var rebuilt = Self._Index()
            var kept = 0
            for entry in self._index.items():
                var live = List[Self._Link]()
                for link in entry.value:
                    if link.strong_count():
                        live.append(link.copy())
                if live:
                    kept += len(live)
                    rebuilt[entry.key] = live^
            self._index = rebuilt^
            var removed = self._entries - kept
            self._entries = kept
            self._limit = max(32, 2 * kept)
            return removed

    def intern(mut self, var value: Self.T) -> Flyweight[Self.T]:
        """Consume the argument, sharing a live equal entry or inserting it.

        Expected amortized O(1) for well-distributed hashes and constant
        key operations. Check full equality on each digest collision.
        A hit destroys the input. No payload copies or escaped borrows.
        """
        comptime if Self.tracked:
            if self._entries >= self._limit:
                _ = self.collect()
        var digest = Self.hash_key(value)
        ref group = self._index.setdefault(digest, List[Self._Link]())
        comptime if Self.tracked:
            var i = 0
            while i < len(group):
                var candidate = group[i].try_upgrade()
                if not candidate:
                    var last = group.pop()
                    if i < len(group):
                        group[i] = last^
                    self._entries -= 1
                else:
                    if candidate.value().ptr()[] == value:
                        return Flyweight[Self.T](candidate.take())
                    i += 1
        else:
            for candidate in group:
                if candidate.ptr()[] == value:
                    return Flyweight[Self.T](candidate.copy())
        var p = Self._Strong(value^)
        comptime if Self.tracked:
            group.append(Self._Link(downgrade=p))
        else:
            group.append(p.copy())
        self._entries += 1
        return Flyweight[Self.T](p^)
