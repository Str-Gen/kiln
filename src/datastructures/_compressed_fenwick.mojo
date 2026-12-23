"""Shared wide sums over declared coordinates for two-dimensional queries."""

from .flat_set import _set_before
from .bounds import _bound_index
from .fenwick_2d import _GridSum


def _coordinate_rank(keys: List[Int], key: Int) -> Int:
    return _bound_index(keys, key, _set_before[Int, False])


def _unique_coordinates(var keys: List[Int]) -> List[Int]:
    sort[stable=True](keys)
    var k = 0
    for i in range(len(keys)):
        if k == 0 or keys[i] != keys[k - 1]:
            keys[k] = keys[i]
            k += 1
    keys.shrink(k)
    return keys^


struct _CompressedFenwick(Copyable, Movable):
    """Callers check input sizes and bound aggregate magnitudes."""

    var keys: List[Int]
    var blocks: List[_GridSum]

    def __init__(out self, var coordinates: List[Int]):
        self = Self(increasing=_unique_coordinates(coordinates^))

    def __init__(out self, *, var increasing: List[Int]):
        # D75 distributes already sorted unique columns to each block.
        self.keys = increasing^
        self.blocks = List[_GridSum](length=len(self.keys), fill=0)

    def add(mut self, key: Int, delta: _GridSum):
        # The caller installed this key when building the universe.
        var i = _coordinate_rank(self.keys, key)
        debug_assert(
            i < len(self.keys) and self.keys[i] == key, "missing coordinate"
        )
        while i < len(self.blocks):
            self.blocks[i] += delta
            i |= i + 1

    def before(self, key: Int) -> _GridSum:
        var end = _coordinate_rank(self.keys, key)
        var total = _GridSum(0)
        while end:
            total += self.blocks[end - 1]
            end &= end - 1
        return total
