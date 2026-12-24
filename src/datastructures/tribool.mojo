"""Three-valued Boolean logic and packed truth and validity columns."""

from std.collections import ImmSpan
from .dynamic_bitset import DynamicBitSet
from ._lane_mask import _lane_mask


enum TriBool(Equatable, ImplicitlyCopyable, Writable):
    """True, false or unknown. Equality compares states, including unknown.

    All operations return owned values in O(1) time and space. Use
    logical_equal for equality that propagates unknown observations.
    """

    case false_value
    case true_value
    case unknown

    @staticmethod
    def from_bool(value: Bool) -> Self:
        """Map an ordinary Boolean to a known state."""
        return Self.true_value if value else Self.false_value

    def value_or(self, fallback: Bool) -> Bool:
        """Use fallback only for an unknown observation."""
        return fallback if self == Self.unknown else self == Self.true_value

    def __invert__(self) -> Self:
        """Negate a known value or preserve unknown."""
        return self if self == Self.unknown else Self.from_bool(
            self == Self.false_value
        )

    def __and__(self, other: Self) -> Self:
        """False dominates. Otherwise propagate any unknown."""
        if self == Self.false_value or other == Self.false_value:
            return Self.false_value
        return other if self == Self.true_value else Self.unknown

    def __or__(self, other: Self) -> Self:
        """True dominates. Otherwise propagate any unknown."""
        if self == Self.true_value or other == Self.true_value:
            return Self.true_value
        return other if self == Self.false_value else Self.unknown

    def __xor__(self, other: Self) -> Self:
        """Report a difference only when both inputs are known."""
        if self == Self.unknown or other == Self.unknown:
            return Self.unknown
        return Self.from_bool(self != other)

    def logical_equal(self, other: Self) -> Self:
        """Compare two known values or return unknown."""
        return ~(self ^ other)


enum _Logic(Equatable, ImplicitlyCopyable):
    case conjunction
    case disjunction
    case difference
    case equivalent


@inline(.always)
def _words[
    width: SIMDLength, //, op: _Logic
](
    a: SIMD[.uint64, width],
    va: SIMD[.uint64, width],
    b: SIMD[.uint64, width],
    vb: SIMD[.uint64, width],
) -> Tuple[SIMD[.uint64, width], SIMD[.uint64, width]]:
    # T is a subset of V. Known false bits are V XOR T. Every
    # expression preserves this invariant, including padding lanes.
    comptime if op == _Logic.conjunction:
        var truth = a & b
        return truth, truth | (va ^ a) | (vb ^ b)
    elif op == _Logic.disjunction:
        var truth = a | b
        return truth, truth | (va & vb)
    else:
        var valid = va & vb
        comptime if op == _Logic.difference:
            return (a ^ b) & valid, valid
        else:
            return ~(a ^ b) & valid, valid


def _validate[width: Int]():
    comptime assert width in (1, 2, 4, 8), "invalid ternary column width"


struct TriBoolColumn(Copyable, Movable, Sized):
    """Own two packed masks over a fixed number of observations.

    Write k = ceil(n/64) and w for a SIMD width of 1, 2, 4 or 8 words.
    Copies and column-valued operations take O(1+k) work and output,
    with O(w) scratch. Inputs may alias. Binary operations reject unequal
    lengths. Empty inputs produce empty columns. No borrows escape.
    """

    var _truth: DynamicBitSet
    var _valid: DynamicBitSet

    def __init__(
        out self, size: Int = 0, fill: TriBool = TriBool.unknown
    ) raises:
        """Fill a nonnegative size in O(1+k) time and space."""
        self._truth = DynamicBitSet(size, fill == TriBool.true_value)
        self._valid = DynamicBitSet(size, fill != TriBool.unknown)

    def __init__(out self, values: ImmSpan[TriBool, _]) raises:
        """Pack a borrowed span in O(1+n) time and O(1+k) space."""
        self = Self(len(values))
        comptime width = 32
        var i = 0
        while i <= len(values) - width:
            var truth = SIMD[.bool, width](fill=False)
            var valid = SIMD[.bool, width](fill=False)
            comptime for j in range(width):
                var v = values[i + j]
                truth[j] = v == TriBool.true_value
                valid[j] = v != TriBool.unknown
            # Each group begins on a half-word boundary.
            self._truth._words[i // 64] |= _lane_mask[width](truth) << UInt64(
                i % 64
            )
            self._valid._words[i // 64] |= _lane_mask[width](valid) << UInt64(
                i % 64
            )
            i += width
        while i < len(values):
            var v = values[i]
            var shift = UInt64(i % 64)
            self._truth._words[i // 64] |= (
                UInt64(v == TriBool.true_value) << shift
            )
            self._valid._words[i // 64] |= UInt64(v != TriBool.unknown) << shift
            i += 1

    @staticmethod
    def from_masks(truth: DynamicBitSet, valid: DynamicBitSet) raises -> Self:
        """Copy equal-length masks. Ignore truth bits at unknown positions."""
        var result = Self()
        result._truth = truth & valid
        result._valid = valid.copy()
        return result^

    def __len__(self) -> Int:
        """Return the number of observations, including unknowns, in O(1)."""
        return len(self._valid)

    def truth_mask(self) -> DynamicBitSet:
        """Copy true positions in O(1+k) time and space."""
        return self._truth.copy()

    def validity_mask(self) -> DynamicBitSet:
        """Copy known positions in O(1+k) time and space."""
        return self._valid.copy()

    def get(self, i: Int) raises -> TriBool:
        """Read a state in O(1). Require 0 <= i < len(self)."""
        if not self._valid.test(i):
            return TriBool.unknown
        return TriBool.from_bool(self._truth.test(i))

    def set(mut self, i: Int, value: TriBool) raises:
        """Replace one state in O(1). Reject invalid indices before mutation."""
        self._truth.set(i, value == TriBool.true_value)
        self._valid.set(i, value != TriBool.unknown)

    def count[width: Int = 1](self, value: TriBool) -> Int:
        """Count a state in O(1+k) time and O(width) scratch. Empty gives zero.
        """
        _validate[width]()
        if value == TriBool.true_value:
            return self._truth.count[width]()
        var known = self._valid.count[width]()
        if value == TriBool.unknown:
            return len(self) - known
        return known - self._truth.count[width]()

    def any(self) -> TriBool:
        """OR all observations in O(1+k) time and O(1) space. Empty gives false.
        """
        if self._truth.any():
            return TriBool.true_value
        return TriBool.false_value if self._valid.all() else TriBool.unknown

    def all(self) -> TriBool:
        """AND all observations in O(1+k) time and O(1) space. Empty gives true.
        """
        if self._truth.all():
            return TriBool.true_value
        for i in range(len(self._truth._words)):
            if self._truth._words[i] != self._valid._words[i]:
                return TriBool.false_value
        return TriBool.unknown

    def _binary[op: _Logic, width: Int](self, other: Self) raises -> Self:
        _validate[width]()
        if len(self) != len(other):
            raise Error("unequal three-valued column lengths")
        var result = Self(len(self))
        var k = len(self._truth._words)
        var i = 0
        comptime if width > 1:
            var a = self._truth._words.unsafe_ptr()
            var va = self._valid._words.unsafe_ptr()
            var b = other._truth._words.unsafe_ptr()
            var vb = other._valid._words.unsafe_ptr()
            var t = result._truth._words.unsafe_ptr()
            var v = result._valid._words.unsafe_ptr()
            while i <= k - width:
                # SAFETY: all six planes contain k live UInt64 words.
                # This complete group requires only scalar alignment.
                var (truth, known) = _words[op](
                    a.unsafe_load[width=width, alignment=8](i),
                    va.unsafe_load[width=width, alignment=8](i),
                    b.unsafe_load[width=width, alignment=8](i),
                    vb.unsafe_load[width=width, alignment=8](i),
                )
                t.unsafe_store[width=width, alignment=8](i, truth)
                v.unsafe_store[width=width, alignment=8](i, known)
                i += width
        while i < k:
            var (truth, known) = _words[op](
                self._truth._words[i],
                self._valid._words[i],
                other._truth._words[i],
                other._valid._words[i],
            )
            result._truth._words[i] = truth
            result._valid._words[i] = known
            i += 1
        return result^

    def logical_and[width: Int = 1](self, other: Self) raises -> Self:
        """Return a packed conjunction. False resolves an unknown partner."""
        return self._binary[_Logic.conjunction, width](other)

    def logical_or[width: Int = 1](self, other: Self) raises -> Self:
        """Return a packed disjunction. True resolves an unknown partner."""
        return self._binary[_Logic.disjunction, width](other)

    def logical_xor[width: Int = 1](self, other: Self) raises -> Self:
        """Return known differences with unknown where either input is unknown.
        """
        return self._binary[_Logic.difference, width](other)

    def logical_equal[width: Int = 1](self, other: Self) raises -> Self:
        """Return known equalities with unknown where either input is unknown.
        """
        return self._binary[_Logic.equivalent, width](other)

    def logical_not[width: Int = 1](self) raises -> Self:
        """Negate known observations into a new column. Preserve unknowns."""
        _validate[width]()
        var result = Self()
        result._valid = self._valid.copy()
        result._truth = self._valid.bit_xor[width](self._truth)
        return result^

    def __and__(self, other: Self) raises -> Self:
        """Apply logical_and at width one."""
        return self.logical_and(other)

    def __or__(self, other: Self) raises -> Self:
        """Apply logical_or at width one."""
        return self.logical_or(other)

    def __xor__(self, other: Self) raises -> Self:
        """Apply logical_xor at width one."""
        return self.logical_xor(other)

    def __invert__(self) raises -> Self:
        """Apply logical_not at width one."""
        return self.logical_not()
