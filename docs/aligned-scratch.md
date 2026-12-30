# Typed alignment and reusable storage

See [checked byte offsets and fixed arrays](alignment.md) and
the [Boost.Align procedure](references.md#boostalign-typed-storage).
The pinned standard library exposes natural alignments, layouts
and allocations. These operations add whole-element boundaries,
checked sizes and lifetime management.

## F289 · Partition at typed boundaries

`typed_alignment[T, minimum]()` returns the greater of T's natural
alignment and minimum. The default minimum is one byte. Require
a positive power of two at compile time. This is a base-address
requirement. It does not change the spacing between elements.

`alignment_window[minimum](span)` accepts mutable or immutable
typed spans of nonzero-size elements. It returns an AlignedWindow
with three counts in elements. Skip prefix elements to the first
aligned element. Body is then the longest consecutive run whose
byte length is a multiple of that same alignment. Suffix counts
the remainder. For an empty span all counts are zero. With no
aligned element, prefix is the full length. An aligned element
with too little room for a full group starts the suffix.
No element is read. Counts are detached from the input. Recompute
them if the span moves to another address. An aligned address
alone does not grant permission to read additional lanes.

Let a be the effective alignment, s the stride in bytes and
g the smaller of a and the largest power of two dividing s.
Advancing an element preserves the address modulo g. When that
residue is nonzero no solution exists. Otherwise divide address,
stride and alignment by g. For period p = a/g greater than one,
the reduced stride is odd and visits every residue modulo p once.
At compile time find the factor mapping this stride to one modulo
p, correcting one low bit at a time. Multiplying the negated
reduced address by this factor modulo p gives the least skip.
When p is one all elements fit. A whole group spans p elements.
The calculation uses O(1) runtime work and space without walking
the span. The compile-time factor needs O(1 + log p) steps.
