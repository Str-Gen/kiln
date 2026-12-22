"""Indexed node ownership with stable handles. See docs/blue1/stable_vector.md."""
from std.memory import ArcPointer, OwnedPointer


@fieldwise_init
struct StableHandle(Copyable, Movable):
    """Opaque token. Copies share identity, without retaining the payload."""

    var _index: ArcPointer[Int]


@fieldwise_init
struct _Cell[T: Movable & Deinitable](Movable):
    var position: ArcPointer[Int]
    var value: Self.T


struct StableVector[T: Movable & Deinitable](Movable, Sized):
    """An ordered array of unique owners. Resolve handles after mutations."""

    var _cells: List[OwnedPointer[_Cell[Self.T]]]

    def __init__(out self):
        self._cells = List[OwnedPointer[_Cell[Self.T]]]()

    def __len__(self) -> Int:
        return len(self._cells)

    def __getitem__(
        ref self, i: Int
    ) raises -> ref[self._cells[0][].value] Self.T:
        """Borrow in O(1). Finish before mutation, transfer or destruction."""
        if i < 0 or i >= len(self):
            raise Error("index out of range")
        return self._cells[i][].value

    def contains(self, h: StableHandle) -> Bool:
        var i = h._index[]
        return (
            0 <= i and i < len(self) and self._cells[i][].position is h._index
        )

    def index(self, h: StableHandle) raises -> Int:
        if not self.contains(h):
            raise Error("invalid stable handle")
        return h._index[]

    def _repair(mut self, start: Int):
        for i in range(start, len(self)):
            self._cells[i][].position[] = i

    def insert(mut self, i: Int, var value: Self.T) raises -> StableHandle:
        if i < 0 or i > len(self):
            raise Error("invalid insertion index")
        var pos = ArcPointer(i)
        self._cells.insert(i, OwnedPointer(_Cell[Self.T](pos, value^)))
        self._repair(i + 1)
        return StableHandle(pos^)

    def erase(mut self, i: Int) raises:
        if i < 0 or i >= len(self):
            raise Error("index out of range")
        var removed = self._cells.pop(i)
        removed[].position[] = -1
        self._repair(i)
