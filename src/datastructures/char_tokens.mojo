"""Tokenize bytes by dropped and retained separator classes."""

from std.bit import count_trailing_zeros
from std.collections import ImmSpan
from std.iter import IterableOwned, Iterator, StopIteration
from .byte_split import ByteRange
from .streaming import ByteSet
from ._lane_mask import _lane_mask


trait SeparatorPolicy:
    """Pure lane-independent classification at constant cost per byte."""

    def classify[
        width: Int
    ](self, x: SIMD[.uint8, width]) -> Tuple[
        SIMD[.bool, width], SIMD[.bool, width]
    ]:
        """Return dropped and kept masks. Kept wins at overlapping lanes."""
        ...


struct ByteSeparators(Copyable, Movable, SeparatorPolicy):
    """Own two fixed byte membership tables. O(1) copy and move."""

    var _dropped: ByteSet
    var _kept: ByteSet

    def __init__(out self, dropped: ImmSpan[UInt8, _], kept: ImmSpan[UInt8, _]):
        """Compile both sets, accepting empty inputs and duplicate bytes.

        No mutation, allocation or retained borrow. If a byte occurs
        in both sets it is kept. O(1+len(dropped)+len(kept)) time and
        O(1) space.
        """
        self._dropped = ByteSet(dropped)
        self._kept = ByteSet(kept)

    @inline(.always)
    def classify[
        width: Int
    ](self, x: SIMD[.uint8, width]) -> Tuple[
        SIMD[.bool, width], SIMD[.bool, width]
    ]:
        """Return membership in dropped and kept, in that order.

        No mutation or allocation. Constant work at fixed width
        1, 8, 16, 32 or 64.
        """
        return self._dropped.matches[width](x), self._kept.matches[width](x)


@fieldwise_init
struct _Tokens[
    width: Int,
    keep_empty: Bool,
    P: SeparatorPolicy & Movable & Deinitable,
    o: ImmOrigin,
](IterableOwned, Iterator, Movable):
    comptime Element = ByteRange
    comptime IteratorOwnedType = Self
    var _bytes: ImmSpan[UInt8, Self.o]
    var _policy: Self.P
    var _start: Int
    var _base: Int
    var _read: Int
    var _pending: UInt64
    var _kept: UInt64
    var _emit_kept: Bool
    var _done: Bool

    def __iter__(var self) -> Self:
        return self^

    def bounds(self) -> Tuple[Int, Optional[Int]]:
        if self._done:
            return 0, {0}
        var left = len(self._bytes) - self._start
        var extra = Int(self._emit_kept)
        comptime if Self.keep_empty:
            if left > (Int.max - 1 - extra) // 2:
                return 1 + extra, None
            return 1 + extra, {1 + extra + 2 * left}
        # A pending literal is before start, hence extra+left fits.
        return extra, {extra + left}

    @inline(.always)
    def _refill(mut self):
        comptime w = Self.width
        var n = len(self._bytes)
        comptime if w > 1:
            while self._read <= n - w:
                self._base = self._read
                # SAFETY: an entire group remains and bytes need no padding.
                var x = self._bytes.unsafe_ptr().unsafe_load[width=w](
                    self._read
                )
                self._read += w
                var (drop, keep) = self._policy.classify[w](x)
                self._pending = _lane_mask(drop | keep)
                if self._pending:
                    self._kept = _lane_mask(keep)
                    comptime if not Self.keep_empty:
                        # Skip a group of dropped separators with no
                        # preceding field and no pending kept byte.
                        if (
                            not self._kept
                            and self._start == self._base
                            and drop.reduce_and()
                        ):
                            self._start = self._read
                            self._pending = 0
                            continue
                    return
        while self._read < n:
            var i = self._read
            self._read += 1
            var (d, k) = self._policy.classify[1](self._bytes[i])
            if d or k:
                self._base = i
                self._pending = 1
                self._kept = UInt64(k)
                return

    @inline(.always)
    def __next__(mut self) raises StopIteration -> ByteRange:
        if self._done:
            raise StopIteration()
        if self._emit_kept:
            self._emit_kept = False
            return ByteRange(self._start - 1, self._start)
        while True:
            if not self._pending:
                self._refill()
                if not self._pending:
                    self._done = True
                    if Self.keep_empty or self._start < len(self._bytes):
                        return ByteRange(self._start, len(self._bytes))
                    raise StopIteration()
            var bit = count_trailing_zeros(self._pending)
            self._pending &= self._pending - 1
            var pos = self._base + Int(bit)
            var retained = ((self._kept >> UInt64(bit)) & 1) != 0
            var first = self._start
            self._start = pos + 1
            if Self.keep_empty or first < pos:
                self._emit_kept = retained
                return ByteRange(first, pos)
            if retained:
                return ByteRange(pos, pos + 1)


def char_tokens[
    o: ImmOrigin,
    P: SeparatorPolicy & Movable & Deinitable,
    //,
    width: Int = 1,
    keep_empty: Bool = False,
](data: ImmSpan[UInt8, o], var policy: P) -> _Tokens[width, keep_empty, P, o]:
    """Borrow unchanged bytes and consume a separator policy.

    Emit gaps between separators and each kept separator as its own
    singleton range. On nonempty input, keep_empty preserves empty
    gaps including at both ends. Empty input yields no tokens.
    Each ByteRange owns its offsets. The one-pass iterator retains
    the data borrow and any policy origins. Use width 1, 8, 16, 32
    or 64. Inspect at most width-1 later bytes beyond a separator.
    O(1) setup and state besides the policy, no allocation by the
    iterator, O(1+n) time for a full traversal. One pull can examine
    the entire remaining input.
    """
    comptime assert width in (1, 8, 16, 32, 64), "invalid tokenizer width"
    return {data, policy^, 0, 0, 0, 0, 0, False, len(data) == 0}
