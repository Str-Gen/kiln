"""Boyer–Moore–Horspool byte search with a linear work limit."""
from std.collections import ImmSpan
from .kmp import KMPPattern


struct HorspoolPattern(Copyable, Movable, Sized):
    """Own a byte pattern and compact shift table. See docs/horspool.md."""

    var _pattern: List[UInt8]
    var _shift: Array[UInt8, 256]

    def __init__(out self, pattern: ImmSpan[UInt8, _]):
        """Copy m live bytes in O(m+256) time and space. Empty is valid."""
        var m = len(pattern)
        self._pattern = List[UInt8]()
        self._pattern.extend(pattern)
        self._shift = Array[UInt8, 256](fill=UInt8(min(m, 255)))
        for i in range(m - 1):
            self._shift[Int(pattern[i])] = UInt8(min(m - 1 - i, 255))

    def __init__(out self, pattern: StringSpan):
        """Compile UTF-8 bytes with the same contract as the span overload."""
        self = Self(pattern.as_bytes())

    def __len__(self) -> Int:
        """Return byte count in O(1), including zero for empty patterns."""
        return len(self._pattern)

    def _verify[
        width: Int
    ](self, data: ImmSpan[UInt8, _], i: Int, mut budget: Int) -> Bool:
        var j = len(self) - 1
        comptime if width > 1:
            while j >= width:
                j -= width
                budget -= width
                # SAFETY: [j,j+width) ends before the matched last byte.
                # Both the pattern and this entire window are live, with
                # only byte alignment required.
                var a = data.unsafe_ptr().unsafe_load[width=width](i + j)
                var b = self._pattern.unsafe_ptr().unsafe_load[width=width](j)
                if a != b:
                    return False
        while j:
            j -= 1
            budget -= 1
            if data[i + j] != self._pattern[j]:
                return False
        return True

    def _search[
        width: Int
    ](self, data: ImmSpan[UInt8, _], start: Int, mut fallback: Int) -> Optional[
        Int
    ]:
        var n = len(data)
        var m = len(self)
        if start < 0 or start > n or m > n - start:
            return None
        if not m:
            return start
        var i = start
        var budget = n - start
        while i <= n - m:
            var last = data[i + m - 1]
            if last == self._pattern[m - 1]:
                if self._verify[width](data, i, budget):
                    return i
            i += Int(self._shift[Int(last)])
            if budget <= 0 and i <= n - m:
                fallback = i
                var hit = KMPPattern[UInt8](self._pattern).find_first(data[i:])
                if hit:
                    return i + hit.value()
                return None
        return None

    def find_first[
        width: Int = 1
    ](self, corpus: ImmSpan[UInt8, _], start: Int = 0) -> Optional[Int]:
        """Borrow bytes. Return first byte offset or None if absent or invalid.

        Width is a positive power of two, default one.
        Empty matches at any start in [0,n]. No mutation or escaping borrows.
        O(n+m+1) worst-case time, O(1) scratch except O(m) on KMP fallback.
        """
        comptime assert width > 0 and (width & (width - 1)) == 0
        var fallback = -1
        return self._search[width](corpus, start, fallback)

    def find_first[
        width: Int = 1
    ](self, corpus: StringSpan, start: Int = 0) -> Optional[Int]:
        """Search UTF-8 bytes with the same contract as the span overload."""
        return self.find_first[width](corpus.as_bytes(), start)
