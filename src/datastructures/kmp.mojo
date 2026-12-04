"""Owning scalar Knuth–Morris–Pratt patterns for sequences and UTF-8 bytes."""

from std.collections import ImmSpan, Span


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
        self._prefix = List[Int](length=len(pattern), fill=0)
        var matched = 0
        for i in range(1, len(pattern)):
            matched = self._advance(matched, self._pattern[i])
            self._prefix[i] = matched

    def __len__(self) -> Int:
        """Return pattern element count in O(1), including zero when empty."""
        return len(self._pattern)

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
