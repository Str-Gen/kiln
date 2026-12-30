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

## F290 · Compute a checked layout

`checked_layout[T, minimum](count)` produces the standard
`Layout` of count consecutive elements at the effective base
alignment from F289. The default minimum is one. Require a
positive element size. Zero length is valid. Negative lengths
raise AlignmentError.negative. If even rounding the byte length
up to that boundary cannot fit an Int, raise overflow before
multiplication. The returned layout's byte view excludes trailing
padding. No storage is allocated. The fixed AlignedBuffer uses the
same check and still requires its specified alignment to meet the
type's natural alignment.

`AlignedLayout()` starts empty with base alignment one. To plan
a record, call `append[T, minimum](count=1)` once per field. Get
the byte offset of the next field, aligned to the effective
requirement, and advance by count ordinary element strides.
The same input checks apply. Zero-length fields can add leading
padding and raise the record's alignment. A failed operation
leaves the layout unchanged.

`len(layout)` is the current end in bytes including interior
padding. `alignment()` is the maximum requirement. `stride()`
adds enough trailing padding for another record. `byte_size(n)`
gives the padded size of n records, zero for zero records or an
empty layout. Negative n raises negative and an unrepresentable
product raises overflow. Every operation and a value copy cost
O(1) time and space. The layout stores only counts and retains
no addresses. Allocate any backing storage separately at the
final alignment and keep the returned offsets with that layout.

Every field alignment divides the maximum because all are powers
of two. Thus shifting a finished record by a stride preserves
every field boundary. Before committing an append, check that
the new end fits the largest representable multiple of the
new maximum. This guarantees the final rounding always succeeds.

## F291 · Manage a live prefix

`AlignedScratch[T, minimum](capacity)` owns aligned storage for
capacity movable, destructible elements. The default minimum is
64 bytes. Use the same alignment, size and error rules as
checked_layout. Construction calls no element constructors.
It takes O(1) work beyond allocation. Memory is O(capacity)
elements plus alignment overhead. Allocator failure follows
the standard allocator's abort policy. Moving the owner transfers
its allocation in O(1) and leaves all element addresses intact.

- `len`, `capacity()` and `remaining()` report the initialized
  count, total slots and unused tail in O(1). Initially length
  is zero, even for a nonzero capacity.
- `span()` borrows just the initialized prefix in O(1), writable
  through a mutable owner. The span can be empty. End borrows
  before moving, dropping or changing the length of the owner.
- `append(value)` consumes one value in O(1) plus its move cost.
  A full buffer raises no_space and destroys the incoming value.
- `extend(count, init_with=f)` appends count generated values.
  Pass the absolute destination index to f in ascending order.
  Check negative count and insufficient space before any call.
  A zero count makes no calls. On error destroy all values built
  by this call, leave the original prefix intact and propagate
  the error. Other callback effects are visible. Both success
  and failure cost O(1 + attempted slots) plus user operations.
- `truncate(n)` requires 0 ≤ n ≤ len and raises invalid_mark
  otherwise. Discard the suffix from n onward. `clear()` removes
  every live element without freeing storage. Neither operation
  grows or reallocates. Empty removals are harmless.

The live length advances only after each successful write. Every
other slot is uninitialized. On rollback, truncation or destruction
only the removed live slots are destroyed, once, in increasing
index order. These operations take O(1 + removed slots) plus
destructor costs, with O(1) scratch. Trivial destruction needs no
loop. Removed contents are no longer accessible and bytes are not
scrubbed.

## F292 · Grow and reuse scratch storage

`reserve(required)` takes an absolute minimum capacity in elements.
Use `reserve[ScratchGrowth.exact]` to grow to exactly the requested
size. The default `ScratchGrowth.geometric` grows to the larger
of required and twice the old capacity, saturating the doubling at
the checked layout limit. Neither mode shrinks. Both preserve the
live length and values. The checks for negative and unrepresentable
requests precede allocation and leave the owner unchanged.

`shrink_to_fit()` sets capacity to the current length. This releases
spare storage, including all slots when empty. `reset(retain_limit=k)`
clears the live prefix and keeps the allocation only if capacity
is at most k. Reject a negative limit without changing any elements.
The default limit is Int.max. Set k to zero to release all slots.

End outstanding borrows before these operations. An unchanged
capacity preserves addresses. A change discards previous addresses.
First allocate a disjoint region. Move only the initialized prefix,
leaving the old slots uninitialized, then release the old allocation
without destroying any moved values. Each remaining element still
has exactly one owner. Trivially movable elements use the standard
library's bulk transfer. Drop costs on reset follow clear.

An unchanged reserve or shrink costs O(1). A change costs O(1+n)
for n live values plus allocation and actual move costs. Peak
storage includes the old and new capacities. Reset additionally
costs O(1+n) plus drops, with no moves of discarded elements.
Starting empty, reserving one more slot before every append with
geometric growth takes O(1) amortized moves per append. The sum
of doubled capacities through N appends is O(N). Exact growth
or frequent shrinking can cost quadratic total moves.
