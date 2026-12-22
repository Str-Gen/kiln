"""Bounded navigation among shared byte snapshots. See docs/blue1/byte_history.md."""

from std.collections import Deque
from std.sys import size_of
from .byte_rope import ByteRope


def _check_bound(k: Int) raises:
    # Each deque doubles when it first fills. Capacity is at most twice
    # the peak live count or four, whichever is larger.
    if k < 0 or k > Int.max // size_of[ByteRope]() // 2:
        raise Error("invalid byte history limit")


struct ByteHistory(Copyable, Movable, Sized):
    """Own a current snapshot and at most limit other versions.

    Copies navigate independently and share immutable rope nodes.
    H retained alternatives need O(H+1) handles, also the copy cost.
    Add the cost of releasing newly unreferenced nodes to each change.
    """

    var _now: ByteRope
    var _past: Deque[ByteRope]
    var _future: Deque[ByteRope]
    var _limit: Int

    def __init__(out self, initial: ByteRope, limit: Int) raises:
        """Share initial, possibly empty. O(1), no past or future.

        Require 0 <= limit <= Int.max // size_of[ByteRope]() // 2.
        """
        _check_bound(limit)
        self._now = initial.copy()
        self._past = Deque[ByteRope](capacity=4, min_capacity=4)
        self._future = Deque[ByteRope](capacity=4, min_capacity=4)
        self._limit = limit

    def __len__(self) -> Int:
        """Return the current length in O(1), zero when empty."""
        return len(self._now)

    def limit(self) -> Int:
        """Return the nonnegative retention bound in O(1)."""
        return self._limit

    def undo_count(self) -> Int:
        """Return available undo steps in O(1), initially zero."""
        return len(self._past)

    def redo_count(self) -> Int:
        """Return available redo steps in O(1), initially zero."""
        return len(self._future)

    def snapshot(self) -> ByteRope:
        """Share the current bytes in O(1). Remains valid after every edit."""
        return self._now.copy()

    def set_limit(mut self, k: Int) raises:
        """Set a valid constructor limit. Zero drops all alternatives.

        Prune oldest past first, then furthest future. Amortized O(1+pruned)
        handle work, O(H+1) worst, plus node release.
        """
        _check_bound(k)
        while len(self._past) + len(self._future) > k:
            if len(self._past):
                _ = self._past.popleft()
            else:
                _ = self._future.popleft()
        self._limit = k

    def clear_history(mut self):
        """Keep current and limit, forget all alternatives. O(H+1) plus release.
        """
        self._past.clear()
        self._future.clear()

    def apply(mut self, next: ByteRope) raises:
        """Commit even equal or empty bytes, discarding R redo versions.

        Evict oldest past when full. O(1+R) amortized handle work,
        O(H+1) worst, plus node release. Share next with the caller.
        """
        if len(self._future):
            self._future.clear()
        if self._limit:
            if len(self._past) == self._limit:
                _ = self._past.popleft()
            self._past.append(self._now.copy())
        self._now = next.copy()

    def replace(mut self, a: Int, b: Int, next: ByteRope) raises:
        """Commit next for [a,b), allowing empty inputs and intervals.

        Require ByteRope.replace bounds. Invalid inputs preserve history.
        Add O(log(max(len(self),len(next))+2)) work and space to apply.
        """
        var edited = self._now.replace(a, b, next)
        self.apply(edited)

    def undo(mut self) raises -> Bool:
        """Move one step back, or return false unchanged when unavailable.

        O(1) amortized time, O(H+1) worst time and space on deque resizing.
        """
        if not len(self._past):
            return False
        var prev = self._past.pop()
        self._future.append(self._now.copy())
        self._now = prev^
        return True

    def redo(mut self) raises -> Bool:
        """Move one step forward, or return false unchanged when unavailable.

        O(1) amortized time, O(H+1) worst time and space on deque resizing.
        """
        if not len(self._future):
            return False
        var next = self._future.pop()
        self._past.append(self._now.copy())
        self._now = next^
        return True
