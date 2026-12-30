"""A fixed scalar classifier for one dimension of a histogram."""


trait BinningAxis(Copyable, Deinitable, Movable, Sized):
    """Stable classifier with 0 through len(self)-1 as regular indices.

    Require nonnegative length. Ordered axes use -1 for underflow.
    Every axis uses len(self) for overflow or missing categories. Copies
    must classify independently and preserve all options.
    """

    comptime Coordinate: Copyable & Deinitable
    comptime ordered: Bool

    def index(self, x: Self.Coordinate) -> Int:
        """Classify without mutating or retaining the input."""
        ...

    def has_underflow(self) -> Bool:
        """Default to storing low exclusions for ordered axes. O(1)."""
        return Self.ordered

    def has_overflow(self) -> Bool:
        """Default to storing high exclusions and unknown labels. O(1)."""
        return True
