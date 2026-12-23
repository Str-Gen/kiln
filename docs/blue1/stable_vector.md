# B04 · stable vector

StableVector[T] is a movable sequence with stable logical handles.
insert(i,value) consumes the value and returns a StableHandle. It
requires 0 ≤ i ≤ n. Indexing and erase require 0 ≤ i < n. Invalid
indices raise before changing the sequence. contains(handle) returns
false for stale or foreign handles and index(handle) raises for them.
The empty sequence accepts insertion at zero. Erase destroys one
payload and invalidates only its handle. No element borrow can cross
structural mutation. Handles survive sequence moves.

A List shifts OwnedPointer cells. Each cell has an independent
ArcPointer index token. After each edit rewrite indices for exactly
the shifted suffix. Membership checks bounds and token identity via
memory/arc_pointer.mojo __is__, so reusing a position cannot revive
a handle. An outstanding handle retains its token alone. The payload
is never relocated after insertion. len, construction, move, indexing,
membership, handle copy and index resolution are O(1). Insert and erase
shift O(n−i) pointers and update that many tokens, plus constant element
work. Geometric List growth adds O(n) worst case and O(1) amortized.
Allow payload move and destructor costs. Storage is retained pointer
capacity plus one cell and token per live element and outstanding
stale tokens. Destruction is linear in live count. Scalar ownership
updates involve scattered stores. Tests track List order, Dict liveness
and move-only payloads.

[Boost replay and timings](references.md#b04)
