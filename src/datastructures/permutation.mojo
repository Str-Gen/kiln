"""Checked gather permutations for borrowed spans."""

from std.collections import ImmSpan, MutSpan
from std.sys import simd_width_of


enum PermutationError(Equatable, ImplicitlyCopyable, Writable):
    """Validation failed before moving any data."""

    case length_mismatch
    case invalid_index
    case duplicate_index


def invert_permutation(
    indices: ImmSpan[Int, _]
) raises PermutationError -> List[Int]:
    """Return owned positions q with q[indices[i]] == i.

    Require each index in [0,n) exactly once. Reject the first bad
    entry from the left. Borrow indices unchanged. Empty gives empty.
    O(n+1) worst-case time and O(1) scratch beyond the n outputs.
    """
    var destinations = List[Int](length=len(indices), fill=-1)
    for i in range(len(indices)):
        var src = indices[i]
        if src < 0 or src >= len(indices):
            raise PermutationError.invalid_index
        if destinations[src] != -1:
            raise PermutationError.duplicate_index
        destinations[src] = i
    return destinations^


def _consume_destinations(mut dest: List[Int], exchange: Some[def(Int, Int)]):
    """Consume a validated permutation by fixing one position per swap."""
    for i in range(len(dest)):
        while dest[i] != i:
            var j = dest[i]
            exchange(i, j)
            # What used to be at i belongs at j. The displaced item
            # carries its previous destination back to position i.
            dest[i] = dest[j]
            dest[j] = j


def _apply_destinations[T: Movable](values: MutSpan[T, _], mut dest: List[Int]):
    def exchange(i: Int, j: Int) {values}:
        # SAFETY: dest maps the whole span bijectively and i != j.
        values.unsafe_swap_elements(i, j)

    _consume_destinations(dest, exchange)


def apply_permutation[
    T: Movable
](values: MutSpan[T, _], indices: ImmSpan[Int, _]) raises PermutationError:
    """Replace each values[i] with the previous values[indices[i]].

    Check length first, then validate as in invert_permutation. Errors
    leave values in place. Leave indices unchanged. Empty is a no-op.
    No copies or escaping borrows. Positions may change. O(n+1) work
    plus at most n swaps, with n scratch indices.
    """
    if len(values) != len(indices):
        raise PermutationError.length_mismatch
    var dest = invert_permutation(indices)
    _apply_destinations(values, dest)


struct Permutation(Copyable, Movable, Sized):
    """An owned gather order and its nontrivial cycle transpositions.

    Reuse across equally sized columns. There are exactly n-c swaps
    for c cycles including fixed points. Copies own independent lists
    with O(n+1) work and space. Never mutate the private plan fields.
    """

    var _sources: List[Int]
    var _swaps: List[Tuple[Int, Int]]

    def __init__(out self, indices: ImmSpan[Int, _]) raises PermutationError:
        """Validate as in invert_permutation and compile in O(n+1) time and space.
        """
        var dest = invert_permutation(indices)
        var swaps = List[Tuple[Int, Int]]()

        def remember(i: Int, j: Int) {mut swaps}:
            swaps.append((i, j))

        _consume_destinations(dest, remember)
        self._sources = List[Int](capacity=len(indices))
        self._sources.extend(indices)
        self._swaps = swaps^

    def __len__(self) -> Int:
        """Return the number of input slots in O(1)."""
        return len(self._sources)

    def swap_count(self) -> Int:
        """Return the exact number of transpositions per application in O(1)."""
        return len(self._swaps)

    def _check(self, n: Int) raises PermutationError:
        if n != len(self):
            raise PermutationError.length_mismatch

    def apply[T: Movable](self, values: MutSpan[T, _]) raises PermutationError:
        """Gather in place, rejecting a length mismatch before mutation.

        O(1) scratch and O(1 + swap_count()) work for constant-cost swaps.
        No copies or retained references. Positions may change. Empty is valid.
        """
        self._check(len(values))
        for pair in self._swaps:
            # SAFETY: construction validated all positions. The span has
            # the plan's length and each pair contains two distinct slots.
            values.unsafe_swap_elements(pair[0], pair[1])

    def apply_inverse[
        T: Movable
    ](self, values: MutSpan[T, _]) raises PermutationError:
        """Scatter each item to its source index, undoing apply.

        Same preconditions, errors, mutation and costs as apply.
        """
        self._check(len(values))
        for i in range(len(self._swaps) - 1, -1, -1):
            # SAFETY: identical pairs to apply, visited in reverse.
            var pair = self._swaps[i]
            values.unsafe_swap_elements(pair[0], pair[1])

    def gathered[
        dtype: DType, //, width: Int = simd_width_of[dtype]()
    ](self, values: ImmSpan[Scalar[dtype], _]) raises PermutationError -> List[
        Scalar[dtype]
    ]:
        """Gather numeric values into a new list without changing the input.

        Require equal lengths, checked before allocating. Empty gives
        empty. Use scalar alignment. Width must be a power of two in
        [1,64]. O(n+1) work with O(width) scratch and n output slots.
        """
        comptime assert width in (
            1,
            2,
            4,
            8,
            16,
            32,
            64,
        ), "invalid gather width"
        var n = len(values)
        self._check(n)
        # SAFETY: the loops below initialize every trivial scalar slot
        # exactly once with no intervening reads or early returns.
        var out = List[Scalar[dtype]](unsafe_uninit_length=n)
        var dst = out.unsafe_ptr()
        var i = 0
        comptime if width > 1:
            var idx = self._sources.unsafe_ptr()
            var src = values.unsafe_ptr()
            while n - i >= width:
                # SAFETY: full groups of indices and outputs are in bounds.
                # All scalar offsets were validated against n at construction.
                var lanes = idx.unsafe_load[width=width](i)
                dst.unsafe_store[width=width](
                    i, src.unsafe_gather[width=width](lanes)
                )
                i += width
        while i < n:
            # SAFETY: i is a fresh slot in the scalar tail.
            dst.unsafe_store(i, values[self._sources[i]])
            i += 1
        return out^
