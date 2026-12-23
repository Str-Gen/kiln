"""Deterministic expansion of caller-supplied seed words."""

from std.collections import ImmSpan, MutSpan


struct SeedSequence(Copyable, Movable, Sized):
    """Owned UInt32 seed material, deterministic expansion on each call."""

    var _words: List[UInt32]

    def __init__(out self, material: ImmSpan[UInt32, _]):
        """Copy s words in O(s) time and storage; empty material is valid."""
        self._words = List[UInt32](capacity=len(material))
        for word in material:
            self._words.append(word)

    def __len__(self) -> Int:
        """Return number of material words in O(1)."""
        return len(self._words)

    def generate(self, output: MutSpan[UInt32, _]):
        """Overwrite n output words in O(s+n) time, O(1) scratch.

        Empty output is a no-op. No retained references or mutation of seed
        material. Each call restarts from that material.
        """
        var n = len(output)
        if n == 0:
            return
        var s = len(self._words)
        var t = (
            11 if n
            >= 623 else 7 if n
            >= 68 else 5 if n
            >= 39 else 3 if n
            >= 7 else (n - 1) // 2
        )
        var p = (n - t) // 2
        var q = p + t
        for i in range(n):
            output[i] = UInt32(0x8B8B8B8B)
        var m = max(s + 1, n)
        var i = 0
        for k in range(m):
            var ip = i - (n - p) if i >= n - p else i + p
            var iq = i - (n - q) if i >= n - q else i + q
            var prev = i - 1 if i > 0 else n - 1
            var mixed = output[i] ^ output[ip] ^ output[prev]
            var r1 = (mixed ^ (mixed >> 27)) * UInt32(1664525)
            var r2 = r1 + UInt32(i)
            if k == 0:
                r2 = r1 + UInt32(s)
            elif k <= s:
                r2 += self._words[k - 1]
            output[ip] += r1
            output[iq] += r2
            output[i] = r2
            i += 1
            if i == n:
                i = 0
        for _ in range(n):
            var ip = i - (n - p) if i >= n - p else i + p
            var iq = i - (n - q) if i >= n - q else i + q
            var prev = i - 1 if i > 0 else n - 1
            var mixed = output[i] + output[ip] + output[prev]
            var r3 = (mixed ^ (mixed >> 27)) * UInt32(1566083941)
            var r4 = r3 - UInt32(i)
            output[ip] ^= r3
            output[iq] ^= r4
            output[i] = r4
            i += 1
            if i == n:
                i = 0
