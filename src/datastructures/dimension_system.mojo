"""Type-level dimensions for application-defined systems of units."""


trait DimensionBase:
    """A distinct base type. Supply a nonempty static display symbol."""

    comptime symbol: StaticString


trait _Basis:
    comptime rank: Int

    @staticmethod
    def validate():
        ...

    @staticmethod
    def index[A: DimensionBase]() -> Int:
        ...

    @staticmethod
    def symbol[i: Int]() -> StaticString:
        ...


struct DimensionSystem[*Bases: DimensionBase](_Basis):
    """An ordered, nonempty list of distinct dimension base types.

    Base[A] names the unit vector for A. Scalar has only zero powers.
    Reordering the types defines another system.
    """

    comptime rank = Self.Bases.length

    def __init__(out self):
        """Validate the system at compile time. Store no runtime data."""
        Self.validate()

    @staticmethod
    def validate():
        """Check nonempty symbols and distinct types at compile time."""
        comptime assert Self.rank > 0, "empty dimension system"
        comptime for i in range(Self.rank):
            comptime assert (
                Self.Bases[i].symbol.byte_length() > 0
            ), "empty dimension symbol"
            comptime for j in range(i):
                comptime assert (
                    Self.Bases[i] != Self.Bases[j]
                ), "repeated dimension base"

    @staticmethod
    def index[A: DimensionBase]() -> Int:
        """Return the zero-based position of a member type in constant time."""
        Self.validate()
        comptime assert Self.Bases.contains[
            A
        ](), "dimension base is not a member"
        var pos = 0
        comptime for i in range(Self.rank):
            comptime if Self.Bases[i] == A:
                pos = i
        return pos

    @staticmethod
    def symbol[i: Int]() -> StaticString:
        """Get the static display symbol at 0 <= i < rank in O(1)."""
        Self.validate()
        comptime assert 0 <= i < Self.rank, "invalid dimension index"
        return Self.Bases[i].symbol

    comptime _component[A: DimensionBase, i: Int] = Int(Self.index[A]() == i)
    comptime Base[A: DimensionBase] = Dimension[
        Self, *ParameterList.Tabulate[Self.rank, Self._component[A, _]]()
    ]
    comptime Scalar = Dimension[Self, *ParameterList.Splat[Self.rank, 0]()]


struct Dimension[System: _Basis, *exponents: Int](ImplicitlyCopyable, Writable):
    """Type-only vector of integer powers in a fixed dimension system."""

    comptime rank = Self.System.rank

    def __init__(out self):
        """Require one power in [-1024,1024] per base at compile time."""
        Self._validate()

    @staticmethod
    def _validate():
        Self.System.validate()
        comptime assert (
            Self.exponents.length == Self.rank
        ), "one power per dimension base"
        comptime for i in range(Self.rank):
            comptime assert (
                -1024 <= Self.exponents[i] <= 1024
            ), "dimension exponent out of range"

    @staticmethod
    def exponent[A: DimensionBase]() -> Int:
        """Look up a member's exponent, in O(1) runtime work."""
        Self._validate()
        comptime i = Self.System.index[A]()
        return Self.exponents[i]

    @staticmethod
    def is_scalar() -> Bool:
        """Return whether every power is zero, a compile-time constant."""
        Self._validate()
        comptime for i in range(Self.rank):
            comptime if Self.exponents[i] != 0:
                return False
        return True

    def powers(self) -> Array[Int, Self.rank]:
        """Copy the powers in system order. O(rank) time and output space."""
        var p = Array[Int, Self.rank](fill=0)
        comptime for i in range(Self.rank):
            p[i] = Self.exponents[i]
        return p^

    def write_to(self, mut writer: Some[Writer]):
        """Append nonzero powers in order, or 1. O(rank + output bytes)."""
        var started = False
        comptime for i in range(Self.rank):
            comptime if Self.exponents[i] != 0:
                if started:
                    writer.write(" ")
                writer.write(Self.System.symbol[i]())
                comptime if Self.exponents[i] != 1:
                    writer.write("^", Self.exponents[i])
                started = True
        if not started:
            writer.write("1")
