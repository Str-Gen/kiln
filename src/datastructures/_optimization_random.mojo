"""Local Philox draws shared by scalar optimizers; no global state."""

from std.random import Random


struct _OptimizationRandom:
    var _generator: Random[]

    def __init__(out self, seed: UInt64):
        self._generator = Random[](seed=seed)

    def bits(mut self) -> UInt64:
        var words = self._generator.step()
        return (UInt64(words[0]) << 32) | UInt64(words[1])

    def unit(mut self) -> Float64:
        return Float64(self.bits() >> 11) * Float64(1.0 / 9007199254740992.0)

    def below(mut self, bound: Int) -> Int:
        var n = UInt64(bound)
        var threshold = (UInt64(0) - n) % n
        var value = self.bits()
        while value < threshold:
            value = self.bits()
        return Int(value % n)
