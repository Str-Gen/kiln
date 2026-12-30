"""Owning scalar Knuth–Morris–Pratt patterns for sequences and UTF-8 bytes."""

from std.collections import ImmSpan, Span


def compute_prefix_function[T: Equatable](pattern: ImmSpan[T, _]) -> List[Int]:
    """Own the prefix function of CLRS 32.4 with zero-based positions.

    Entry i is the length of the longest proper prefix of pattern[:i+1]
    that is also its suffix. Empty gives []. Require stable equivalence.
    O(m+1) worst-case comparisons and time, O(1) scratch beyond the result.
    No element copies, mutation or retained borrows.
    """
    var prefix = List[Int](length=len(pattern), fill=0)
    var matched = 0
    for i in range(1, len(pattern)):
        while pattern[matched] != pattern[i]:
            if not matched:
                break
            matched = prefix[matched - 1]
        else:
            matched += 1
        prefix[i] = matched
    return prefix^


struct KMPPattern[T: Copyable & Deinitable & Equatable](
    Copyable, Movable, Sized
):
    """Reusable pattern with O(m) preprocessing/storage and O(n) search.

    Equality must be a stable equivalence relation. Bounds assume constant-cost
    equality/copy/destruction. Copies own independent O(m) storage; moves O(1).
    No public mutation or escaping references; searches borrow inputs and do
    not invalidate them. See docs/kmp.md for invariants and full bounds.
    """

    var _pattern: List[Self.T]
    var _prefix: List[Int]

    def __init__(out self, pattern: List[Self.T]):
        """Borrow List input with the same contract as the span overload."""
        self = Self(Span(pattern))

    def __init__(out self, pattern: ImmSpan[Self.T, _]):
        """Copy live elements and compile in O(m+1) time/space; empty allowed.
        """
        self._pattern = List[Self.T](capacity=len(pattern))
        for value in pattern:
            self._pattern.append(value.copy())
        self._prefix = compute_prefix_function(pattern)

    def __len__(self) -> Int:
        """Return pattern element count in O(1), including zero when empty."""
        return len(self._pattern)

    def prefix_function(self) -> type_of(Span(self._prefix)):
        """Borrow the table of compute_prefix_function in O(1)."""
        return Span(self._prefix)

    def _advance(self, var matched: Int, value: Self.T) -> Int:
        while True:
            if self._pattern[matched] == value:
                return matched + 1
            if matched == 0:
                return 0
            matched = self._prefix[matched - 1]

    def find_first(self, corpus: List[Self.T]) -> Optional[Int]:
        """Borrow List input with the same contract as the span overload."""
        return self.find_first(Span(corpus))

    def find_first(self, corpus: ImmSpan[Self.T, _]) -> Optional[Int]:
        """First zero-based offset, or None; empty pattern returns Some(0).

        O(n+1) worst-case time, O(1) auxiliary space; no mutation/allocation
        of corpus storage. No preconditions beyond the equality contract.
        """
        if len(self) == 0:
            return Optional[Int](0)
        var matched = 0
        for i in range(len(corpus)):
            matched = self._advance(matched, corpus[i])
            if matched == len(self):
                return Optional[Int](i + 1 - matched)
        return None

    def find_all(self, corpus: List[Self.T]) -> List[Int]:
        """Borrow List input with the same contract as the span overload."""
        return self.find_all(Span(corpus))

    def find_all(self, corpus: ImmSpan[Self.T, _]) -> List[Int]:
        """Owned ascending offsets, including overlaps; absent gives [].

        Empty pattern matches every boundary 0..n, including inside UTF-8
        encodings when elements are bytes. O(n+k+1) time, O(k+1) output
        storage and O(1) auxiliary space for k matches. No input mutation.
        """
        var result = List[Int]()
        if len(self) == 0:
            for i in range(len(corpus)):
                result.append(i)
            result.append(len(corpus))
            return result^
        var matched = 0
        for i in range(len(corpus)):
            matched = self._advance(matched, corpus[i])
            if matched == len(self):
                result.append(i + 1 - matched)
                # Retain the longest border to discover overlapping matches.
                matched = self._prefix[matched - 1]
        return result^


struct KMPStringPattern(Copyable, Movable, Sized):
    """UTF-8 byte matching without normalization or case folding.

    Owns the compiled bytes. All lengths/offsets are bytes, not codepoints.
    Same ownership, equality and complexity contracts as KMPPattern[UInt8].
    """

    var _compiled: KMPPattern[UInt8]

    def __init__(out self, pattern: StringSpan):
        """Copy/compile m UTF-8 bytes in O(m+1) time/space; empty allowed."""
        self._compiled = KMPPattern[UInt8](pattern.as_bytes())

    def __len__(self) -> Int:
        """Return the pattern's byte length in O(1)."""
        return len(self._compiled)

    def find_first(self, corpus: StringSpan) -> Optional[Int]:
        """First byte offset or None; empty returns 0. O(n+1) time/O(1) space.

        Borrow bytes without copying; no mutation or escaping references.
        """
        return self._compiled.find_first(corpus.as_bytes())

    def find_all(self, corpus: StringSpan) -> List[Int]:
        """All overlapping byte offsets; empty matches all n+1 byte boundaries.

        O(n+k+1) time/O(k+1) output space; borrow corpus, return owned offsets.
        """
        return self._compiled.find_all(corpus.as_bytes())


enum KMPError(Equatable, ImplicitlyCopyable, Writable):
    """The absolute offset or count of emitted offsets cannot fit in Int."""

    case offset_overflow


struct KMPMatcher[T: Copyable & Deinitable & Equatable](Copyable, Movable):
    """Resumable search over a sequence of borrowed chunks.

    Own the compiled pattern and O(1) stream state. Require the same stable
    equality as KMPPattern. Copies are independent O(m+1) snapshots, moves
    cost O(1). No chunk storage or references survive a call.
    """

    var _compiled: KMPPattern[Self.T]
    var _matched: Int
    var _consumed: Int
    var _emitted_initial: Bool

    def __init__(out self, var compiled: KMPPattern[Self.T]):
        """Take ownership of a compiled pattern (possibly empty) in O(1)."""
        self._compiled = compiled^
        self._matched = 0
        self._consumed = 0
        self._emitted_initial = False

    def __init__(out self, pattern: ImmSpan[Self.T, _]):
        """Copy and compile m elements in O(m+1) time and space."""
        self = Self(KMPPattern[Self.T](pattern))

    def consumed(self) -> Int:
        """Return the number of elements fed since reset in O(1)."""
        return self._consumed

    def reset(mut self):
        """Restart at offset zero in O(1), retaining the compiled pattern."""
        self._matched = 0
        self._consumed = 0
        self._emitted_initial = False

    def feed(mut self, chunk: ImmSpan[Self.T, _]) raises KMPError -> List[Int]:
        """Emit owned absolute start indices of new matches, including overlaps.

        An empty pattern emits zero on the first feed (even if empty) and one
        new boundary per element. Empty chunks otherwise emit nothing.
        Reject Int overflow before changing state. Across c calls with n
        elements and k hits, O(n+c+k) time and O(1) scratch beyond outputs.
        A single element can traverse O(m) borders. See docs/kmp.md.
        """
        var n = len(chunk)
        if n > Int.max - self._consumed:
            raise KMPError.offset_overflow
        if len(self._compiled) == 0:
            var first = Int(not self._emitted_initial)
            if n > Int.max - first:
                raise KMPError.offset_overflow
            var boundaries = List[Int](capacity=n + first)
            if first:
                boundaries.append(0)
                self._emitted_initial = True
            for i in range(n):
                boundaries.append(self._consumed + i + 1)
            self._consumed += n
            return boundaries^

        var hits = List[Int]()
        for i in range(n):
            self._matched = self._compiled._advance(self._matched, chunk[i])
            if self._matched == len(self._compiled):
                hits.append(self._consumed + i + 1 - self._matched)
                # Retain this border even when the match ends at a chunk cut.
                self._matched = self._compiled._prefix[self._matched - 1]
        self._consumed += n
        return hits^
