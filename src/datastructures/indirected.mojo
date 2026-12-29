"""Read through borrowed owners without taking a share or copying payloads."""

from std.builtin.rebind import downcast
from std.collections import ImmSpan
from std.iter import Iterable, Iterator, StopIteration
from std.memory import ArcPointer, OwnedPointer

from .strided_view import ViewError


# A unique pointee has an interior origin. ArcPointer borrows from the
# owner directly. Bound either result by the same immutable owner span.
trait _Deref:
    comptime Owner: Movable & Deinitable
    comptime Value: Movable & Deinitable

    @staticmethod
    def read[
        o: ImmOrigin
    ](ref[o] owner: Self.Owner) -> ref[
        o, OwnedPointer[Self.Value]._InteriorOrigin[o]
    ] Self.Value:
        ...


struct _Unique[T: Movable & Deinitable](_Deref):
    comptime Owner = OwnedPointer[Self.T]
    comptime Value = Self.T

    @staticmethod
    def read[
        o: ImmOrigin
    ](ref[o] owner: Self.Owner) -> ref[
        o, OwnedPointer[Self.Value]._InteriorOrigin[o]
    ] Self.Value:
        return owner[]


struct _Shared[T: Movable & Deinitable](_Deref):
    comptime Owner = ArcPointer[Self.T]
    comptime Value = Self.T

    @staticmethod
    def read[
        o: ImmOrigin
    ](ref[o] owner: Self.Owner) -> ref[
        o, OwnedPointer[Self.Value]._InteriorOrigin[o]
    ] Self.Value:
        return owner[]


@fieldwise_init
struct _Cursor[P: _Deref, o: ImmOrigin](Copyable, Movable):
    var owners: ImmSpan[Self.P.Owner, Self.o]
    var i: Int

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.o):
        var left = self.owners.__len__() - self.i
        return left, {left}

    def __next__(
        mut self,
    ) raises StopIteration -> ref[
        Self.o, OwnedPointer[Self.P.Value]._InteriorOrigin[Self.o]
    ] Self.P.Value:
        if self.i == len(self.owners):
            raise StopIteration()
        self.i += 1
        return Self.P.read(self.owners[self.i - 1])


@fieldwise_init
struct _Read[P: _Deref, o: ImmOrigin](Copyable, Iterator, Movable):
    comptime Element = downcast[Self.P.Value, Copyable]
    var cursor: _Cursor[Self.P, Self.o]

    def bounds(self) -> Tuple[Int, Optional[Int]] __accesses(none Self.o):
        return self.cursor.bounds()

    def __next__(
        mut self,
    ) raises StopIteration -> ref[
        Self.o, OwnedPointer[Self.P.Value]._InteriorOrigin[Self.o]
    ] Self.Element:
        return rebind[Self.Element](self.cursor.__next__())


@fieldwise_init
struct _Indirect[P: _Deref, o: ImmOrigin](
    Copyable, Iterable where conforms_to(P.Value, Copyable), Movable, Sized
):
    comptime IteratorType[m: Bool, //, src: Origin[mut=m]]: Iterator = _Read[
        Self.P, Self.o
    ]
    var owners: ImmSpan[Self.P.Owner, Self.o]

    def __len__(self) -> Int __accesses(none Self.o):
        return self.owners.__len__()

    def __getitem__(
        self, i: Int
    ) raises ViewError -> ref[
        Self.o, OwnedPointer[Self.P.Value]._InteriorOrigin[Self.o]
    ] Self.P.Value:
        """Borrow one pointee in O(1), rejecting invalid indices."""
        if i < 0 or i >= len(self.owners):
            raise ViewError.index_out_of_bounds
        return Self.P.read(self.owners[i])

    def __iter__(
        ref self,
    ) -> Self.IteratorType[origin_of(self)] where conforms_to(
        Self.P.Value, Copyable
    ):
        """Start a constant-space traversal in O(1)."""
        return {{self.owners, 0}}

    def __iter__(
        ref self,
    ) -> _Cursor[Self.P, Self.o] where not conforms_to(Self.P.Value, Copyable):
        """Borrow even move-only pointees in direct loops."""
        return {self.owners, 0}


def indirected[
    T: Movable & Deinitable, o: ImmOrigin
](owners: ImmSpan[OwnedPointer[T], o]) -> _Indirect[_Unique[T], o]:
    """Borrow unique owners and read their payloads in order.

    Keep the owners stable for the lifetime of the view and all references.
    No allocation or transfer. Construction, copying the view, indexing,
    length and each step cost O(1). An empty span yields no values.
    """
    return {owners}


def indirected[
    T: Movable & Deinitable, o: ImmOrigin
](owners: ImmSpan[ArcPointer[T], o]) -> _Indirect[_Shared[T], o]:
    """Borrow shared owners in order, preserving duplicate references.

    Keep both owners and pointees stable, including through other aliases.
    No reference count changes. Same costs and empty behavior as the
    unique owner overload.
    """
    return {owners}
