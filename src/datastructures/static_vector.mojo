"""An owning, fixed-capacity vector with an initialized inline prefix."""

from std.iter import Iterable, Iterator, StopIteration
from std.memory import (
    MaybeUninit,
    unsafe_destroy_n,
    unsafe_uninit_copy_n,
    unsafe_uninit_move_n,
)


@fieldwise_init
struct _BorrowedElements[mut: Bool, //, T: Movable, origin: Origin[mut=mut]](
    Movable
):
    # Mojo 1.3's Span iterator requires Copyable. Direct for loops can
    # borrow move-only elements without producing an owned Iterator.Element.
    var values: Span[Self.T, Self.origin]
    var index: Int

    def __next__(mut self) raises StopIteration -> ref[Self.origin] Self.T:
        if self.index == len(self.values):
            raise StopIteration()
        self.index += 1
        return self.values[self.index - 1]


struct StaticVector[T: Movable & Deinitable, N: Int](
    Copyable where conforms_to(T, Copyable),
    Iterable where conforms_to(T, Copyable),
    Movable,
    Sized,
):
    """Own up to N live elements inline, with no container allocation.

    Exactly [0, len(self)) is initialized. Finish using references, spans
    and iterators before structural mutation, move or destruction. O(N+1)
    storage. Costs assume constant-time element operations.
    """

    comptime _Elements[owner: Origin] = owner._get_owned_interior["element"]
    comptime IteratorType[
        iterable_mut: Bool, //, iterable_origin: Origin[mut=iterable_mut]
    ]: Iterator = Span[
        Self.T, Self._Elements[iterable_origin]
    ].IteratorOwnedType

    var _storage: MaybeUninit[Array[Self.T, Self.N]]
    var _len: Int

    def __init__(out self):
        """Create an empty vector, O(1). N may be zero."""
        comptime assert Self.N >= 0, "capacity must be nonnegative"
        self._storage = {}
        self._len = 0

    def _data(ref self) -> Pointer[Self.T, origin_of(self)]:
        # SAFETY: Array has contiguous, T-aligned storage. Only the live
        # prefix may be read. An empty prefix is never dereferenced.
        return self._storage.unsafe_ptr().unsafe_bitcast[Self.T]()

    def __init__(out self, *, deinit move: Self):
        """Transfer all n live elements to new inline storage, O(n+1)."""
        self._storage = {}
        self._len = move._len
        # SAFETY: Fresh destination and exactly n live source elements.
        unsafe_uninit_move_n[overlapping=False](
            dest=self._data(), src=move._data(), count=self._len
        )
        move._storage^.unsafe_forget()

    def __init__(out self, *, copy: Self) where conforms_to(Self.T, Copyable):
        """Copy the live prefix in O(n+1), with T's value semantics."""
        self._storage = {}
        self._len = copy._len
        # SAFETY: Fresh disjoint destination of capacity N >= n.
        unsafe_uninit_copy_n[overlapping=False](
            dest=self._data(), src=copy._data(), count=self._len
        )

    def __deinit__(deinit self):
        """Destroy the live prefix in O(n+1)."""
        self.clear()
        # SAFETY: clear left all slots uninitialized.
        self._storage^.unsafe_forget()

    def __len__(self) -> Int:
        """Return the number of live elements, zero when empty, in O(1)."""
        return self._len

    def capacity(self) -> Int:
        """Return the fixed bound N in O(1)."""
        return Self.N

    def span(ref self) -> Span[Self.T, Self._Elements[origin_of(self)]]:
        """Borrow the initialized prefix with the owner's mutability, O(1)."""
        # SAFETY: These elements are live until structural mutation. The
        # interior origin ties them to self and invalidates them on mutation.
        var data = self._data().unsafe_origin_cast[
            Self._Elements[origin_of(self)]
        ]()
        return Span(unsafe_ptr=data, length=self._len)

    def __getitem__(
        ref self, index: Int
    ) raises -> ref[Self._Elements[origin_of(self)]] Self.T:
        """Borrow element index in O(1). Raise outside [0,n)."""
        self._check_index(index)
        return self.span()[index]

    def _check_index(self, index: Int) raises:
        if index < 0 or index >= self._len:
            raise Error("StaticVector index out of range")

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(Self.T, Copyable):
        """Borrow in index order, O(1) setup and O(n+1) total."""
        return self.span().__iter__()

    def __iter__(
        ref self,
    ) -> _BorrowedElements[
        Self.T, Self._Elements[origin_of(self)]
    ] where not conforms_to(Self.T, Copyable):
        """Borrow move-only values in index order, O(1) setup and O(n+1) total.
        """
        return {self.span(), 0}

    def append(mut self, var value: Self.T) raises:
        """Consume value in O(1). If full, raise before changing the vector."""
        if self._len == Self.N:
            raise Error("StaticVector is full")
        self._append(value^)

    def try_append(mut self, var value: Self.T) -> Optional[Self.T]:
        """Append in O(1) and return None, or return value intact if full."""
        if self._len == Self.N:
            return value^
        self._append(value^)
        return None

    def _append(mut self, var value: Self.T):
        # SAFETY: Both callers established a free slot at the end.
        self._data().unsafe_offset(self._len).unsafe_write(value^)
        self._len += 1

    def _shift(mut self, start: Int, dest: Int, count: Int):
        if count == 0:
            return
        # SAFETY: The suffix is live and the one extra destination is empty.
        # Only this overlap-aware call may alias the two ranges. Its untracked
        # destination cannot escape. Moves run toward the hole, as in List.
        var data = self._data()
        unsafe_uninit_move_n[overlapping=True](
            dest=data.unsafe_offset(dest).unsafe_origin_cast[
                MutUntrackedOrigin
            ](),
            src=data.unsafe_offset(start),
            count=count,
        )

    def insert(mut self, index: Int, var value: Self.T) raises:
        """Consume value and shift the suffix right, O(n-index+1).

        Full or index outside [0,n] raises before changing the vector.
        """
        if index < 0 or index > self._len:
            raise Error("StaticVector insertion index out of range")
        if self._len == Self.N:
            raise Error("StaticVector is full")
        self._shift(index, index + 1, self._len - index)
        # SAFETY: The shift (or the free end) left index uninitialized.
        self._data().unsafe_offset(index).unsafe_write(value^)
        self._len += 1

    def pop(mut self) raises -> Self.T:
        """Transfer the last element out in O(1). Empty raises."""
        return self.pop(self._len - 1)

    def pop(mut self, index: Int) raises -> Self.T:
        """Take slot index and close its gap, O(n-index+1). Raise outside [0,n).
        """
        self._check_index(index)
        # SAFETY: index was live. Its hole receives the following suffix.
        var value = self._data().unsafe_offset(index).unsafe_take_pointee()
        self._shift(index + 1, index, self._len - index - 1)
        self._len -= 1
        return value^

    def clear(mut self):
        """Destroy all n elements in O(n+1). Empty is a no-op."""
        # SAFETY: Only the initialized prefix is destroyed.
        unsafe_destroy_n(self._data(), self._len)
        self._len = 0

    def _move_to(mut self, mut destination: List[Self.T]):
        """Transfer the prefix in order to SmallVector's reserved heap."""
        for i in range(self._len):
            # SAFETY: Each live slot is consumed exactly once, in order.
            destination.append(
                self._data().unsafe_offset(i).unsafe_take_pointee()
            )
        self._len = 0
