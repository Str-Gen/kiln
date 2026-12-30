"""The owning priority queue protocol shared by Kiln's heaps. See docs/heaps.md."""


def _heap_less[T: Comparable](a: T, b: T) -> Bool:
    return a < b


trait PriorityHeap(Copyable, Deinitable, Sized):
    """Owning priority queue protocol; operation bounds depend on the variant.

    push takes ownership; peek copies; pop transfers. Empty peek/pop raise.
    merge empties a distinct donor. Ordering is a stable strict weak order,
    and the value ordered first by it is the minimum.
    minimum, extract_min and union are the textbook names for peek, pop
    and merge.
    """

    comptime Element: Copyable & Deinitable & Comparable

    def __init__(out self):
        ...

    def push(mut self, var value: Self.Element):
        ...

    def peek(self) raises -> Self.Element:
        ...

    def pop(mut self) raises -> Self.Element:
        ...

    def merge(mut self, mut other: Self):
        ...

    def clear(mut self):
        ...

    def validate(self) raises:
        ...

    def minimum(self) raises -> Self.Element:
        """Return a copy of the first value, as peek does. Empty raises."""
        return self.peek()

    def extract_min(mut self) raises -> Self.Element:
        """Remove and return the first value, as pop does. Empty raises."""
        return self.pop()

    def union(mut self, mut other: Self):
        """Move every value of a distinct heap into this one, as merge does."""
        self.merge(other)
