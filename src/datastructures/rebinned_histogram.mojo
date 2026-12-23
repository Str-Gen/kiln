"""Checked regrouping of regular counts. See docs/blue1/rebinned_histogram.md."""

from .histogram import RegularAxis, RegularHistogram, _add_count


enum RebinRemainder(Equatable, ImplicitlyCopyable, Writable):
    """Keep a short final group, send it to overflow or reject it."""

    case keep
    case to_overflow
    case require_exact

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


enum RebinFlow(Equatable, ImplicitlyCopyable, Writable):
    """Keep flows separate or include them in the nearest regular group."""

    case keep
    case fold

    def __eq__(self, other: Self) -> Bool:
        return self._get_enum_discriminant() == other._get_enum_discriminant()


struct RebinnedHistogram(Copyable, Movable, Sized):
    """Own grouped counts and the original classifier. No storage escapes.

    Copying G groups takes O(G) time and space. Queries and updates are O(1).
    """

    var _axis: RegularAxis
    var _factor: Int
    var _flows: RebinFlow
    var _counts: List[UInt64]

    def __init__(
        out self,
        h: RegularHistogram,
        factor: Int,
        remainder: RebinRemainder,
        flows: RebinFlow,
    ) raises:
        """Group B original bins in O(B) time, O(G) output and O(1) scratch.

        Borrow h. Require factor > 0 and at least one group. Reject a
        forbidden remainder or count overflow without changing h.
        """
        if factor <= 0:
            raise Error("rebin factor must be positive")
        var groups = len(h) // factor
        if len(h) % factor:
            if remainder == RebinRemainder.require_exact:
                raise Error("incomplete final group")
            if remainder == RebinRemainder.keep:
                groups += 1
        if not groups:
            raise Error("rebin would leave no regular groups")
        self._axis = h._axis
        self._factor = factor
        self._flows = flows
        self._counts = List[UInt64](length=groups + 2, fill=0)
        for i in range(len(h)):
            self._add(i, h[i])
        self._add(-1, h.underflow())
        self._add(len(h), h.overflow())

    def __len__(self) -> Int:
        """Number of regular groups excluding flows."""
        return len(self._counts) - 2

    def _destination(self, raw: Int) -> Int:
        # raw is -1, a source bin, or B. For an incomplete group routed
        # to overflow the quotient already equals the new group count.
        if raw < 0:
            return -1 if self._flows == RebinFlow.keep else 0
        var group = len(self) if raw == len(self._axis) else raw // self._factor
        if self._flows == RebinFlow.fold and group == len(self):
            return group - 1
        return group

    def _add(mut self, raw: Int, count: UInt64) raises:
        var slot = self._destination(raw) + 1
        _add_count(self._counts, slot, count)

    def index(self, x: Float64) -> Int:
        """Classify a new sample. Separate flows are -1 and G. NaN flows high.
        """
        var slot = self._axis._slot(x)
        if slot == len(self._axis):
            return self._destination(-1)
        return self._destination(min(slot, len(self._axis)))

    def fill(mut self, x: Float64, count: UInt64 = 1) raises:
        """Add count under the same grouping. Overflow raises unchanged."""
        var slot = self.index(x) + 1
        _add_count(self._counts, slot, count)

    def source_range(self, i: Int) raises -> Tuple[Int, Int]:
        """Original [begin,end) before flow folding. Raise outside [0,G)."""
        if i < 0 or i >= len(self):
            raise Error("group index out of bounds")
        var begin = i * self._factor
        return (begin, begin + min(self._factor, len(self._axis) - begin))

    def __getitem__(self, i: Int) raises -> UInt64:
        """Read a regular group, raising outside [0,G)."""
        if i < 0 or i >= len(self):
            raise Error("group index out of bounds")
        return self._counts[i + 1]

    def underflow(self) -> UInt64:
        """Read the low flow, always zero after folding."""
        return self._counts[0]

    def overflow(self) -> UInt64:
        """Read the high flow, always zero after folding."""
        return self._counts[len(self) + 1]
