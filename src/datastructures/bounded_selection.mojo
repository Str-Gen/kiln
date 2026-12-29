"""Stable streaming selection into bounded storage. See docs/bounded-selection.md."""

from std.collections import ImmSpan, MutSpan


@fieldwise_init
struct PartitionCounts(Equatable, ImplicitlyCopyable, Writable):
    """Written lengths of the two stable prefixes. Constant storage."""

    var matched: Int
    """Items written to the true destination."""

    var rejected: Int
    """Items written to the false destination."""

    def consumed(self) -> Int:
        """Return the input prefix length in constant time."""
        return self.matched + self.rejected


def partition_copy[
    T: Copyable & Deinitable
](
    source: ImmSpan[T, _],
    matches: MutSpan[T, _],
    rejects: MutSpan[T, _],
    selected: Some[def(T) -> Bool],
) -> PartitionCounts:
    """Copy each item to its selected destination in source order.

    Require three disjoint spans and initialized outputs. Replace only
    written slots. Retain no references. Test once per item until its
    destination is full. This last item is tested but not consumed.
    Resume at counts.consumed(). Empty input gives two zeros.
    O(1 + consumed) work plus predicate, copy and destruction costs.
    Constant auxiliary space.
    """
    var yes = 0
    var no = 0
    for i in range(len(source)):
        if selected(source[i]):
            if yes == len(matches):
                break
            matches[yes] = source[i].copy()
            yes += 1
        else:
            if no == len(rejects):
                break
            rejects[no] = source[i].copy()
            no += 1
    return PartitionCounts(yes, no)
