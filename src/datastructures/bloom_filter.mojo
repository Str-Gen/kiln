"""Fixed-space approximate UInt64 membership. See docs/blue1/bloom_filter.md."""
from .dynamic_bitset import DynamicBitSet


def _mix(var x: UInt64) -> UInt64:
    x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9
    x = (x ^ (x >> 27)) * 0x94D049BB133111EB
    return x ^ (x >> 31)


struct BloomFilter(Copyable, Movable):
    """Fixed bit budget with an explicit positive probe count."""

    var _bits: DynamicBitSet
    var _probes: Int
    var _seed: UInt64
    var _occupied: Int

    def __init__(out self, bits: Int, probes: Int, seed: UInt64) raises:
        if bits <= 0 or probes <= 0:
            raise Error("positive bit and probe counts required")
        self._bits = DynamicBitSet(bits)
        self._probes = probes
        self._seed = seed
        self._occupied = 0

    def occupied(self) -> Int:
        return self._occupied

    def _index(self, key: UInt64, j: Int) -> Int:
        return Int(
            _mix((key ^ self._seed) + UInt64(j + 1) * 0x9E3779B97F4A7C15)
            % UInt64(len(self._bits))
        )

    def insert(mut self, key: UInt64) raises:
        for j in range(self._probes):
            var i = self._index(key, j)
            if not self._bits.test(i):
                self._bits.set(i)
                self._occupied += 1

    def may_contain(self, key: UInt64) raises -> Bool:
        for j in range(self._probes):
            if not self._bits.test(self._index(key, j)):
                return False
        return True

    def clear(mut self):
        self._bits.reset_all()
        self._occupied = 0
