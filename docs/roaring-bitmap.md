# RoaringBitmap: scalar compressed integer sets

`RoaringBitmap` owns unique `UInt32` IDs across `[0, 2^32)`. It complements
`DynamicBitSet`, whose storage follows a caller-selected dense universe.
`len(bitmap)` is cardinality, not universe size. Every UInt32 argument is valid;
callers must range-check wider/signed data before narrowing it to UInt32.

```mojo
from datastructures import RoaringBitmap

var tags = RoaringBitmap()
_ = tags.insert(7)
_ = tags.insert(4000000000)
var published = RoaringBitmap()
_ = published.insert(7)
var matches = tags & published
print(matches.to_list())  # [7]
```

## API and ownership

- Construction creates an empty set. `insert(id)` returns whether it added a
  member; duplicate insertion leaves the set unchanged. `remove(id)` returns
  whether it removed a member; absent removal is a no-op.
- `id in bitmap` is read-only membership; empty membership is false.
- `search(id)` and `delete(id)` are the textbook names for `in` and `remove`.
- `minimum()` and `maximum()` raise on an empty set. `successor(id)` and
  `predecessor(id)` return the nearest strictly greater or smaller member, or
  `None`. `rank(id)` counts members strictly less than id. For all of these
  id need not be present. `select(k)` returns the member of zero-based rank k
  and raises outside `[0, len(bitmap))`.
- `union(other)` / `|` and `intersection(other)` / `&` return independent sets.
  Inputs may be the same object. Empty is union's identity and intersection's
  absorbing element. Neither input is mutated.
- `to_list()` returns an independent ascending `List[UInt32]`, empty for an
  empty set. `copy()` deep-copies storage. Moving transfers ownership.
- `clear()` empties the set and releases all capacity. No references or
  iterators escape, so mutations invalidate no public handles or snapshots.

There is no generic element type: the 32-bit domain is part of the format.
Run containers, serialization/wire compatibility, SIMD kernels, range insertion,
and additional Boolean operations are deferred. No speedup is claimed.

## Representation and correctness

The sorted directory contains one nonempty container per high-16-bit prefix.
An array container owns ascending, unique UInt16 suffixes and has at most 4096
members; a bitmap container owns exactly 1024 UInt64 words and has more than
4096 members. The inactive list is empty and its allocation is released.
Container counts and the whole-set count are maintained exactly.

Binary searches preserve the partition into keys below the query and keys at
least equal to it. Array insertion/removal preserves order and uniqueness;
bitmap mutation changes only the selected bit and adjusts cardinality only
when its old value differs. Promotion sets each array member's bit, and
normalization enumerates set bits in ascending word/bit order. Both preserve
the represented set. Empty containers are removed from the directory.

The directory merge consumes prefixes in increasing order. Unequal prefixes
contribute only to union; equal prefixes use a local operation. Array/array
operations consume sorted suffixes with two cursors. Mixed intersection tests
each array member against the bitmap; mixed union copies the bitmap and sets
the array members. Bitmap/bitmap operations combine corresponding words and
recount. Normalizing and omitting empty results restores all invariants.

CLRS, *Introduction to Algorithms*, fourth edition, §§2.1 and 2.3 provide the
loop-invariant and merge foundations; §10.1 provides array storage context and
§11.1 direct addressing. This is an independent native implementation. The
user-supplied [Roaring paper, v6](https://arxiv.org/abs/1709.07821v6) supplies
research context for the partition and representation, not an external code
comparison target. See [reference policy and gap](references.md#compressed-integer-sets).

## Complexity and memory

Bounds exclude allocator latency and assume constant-time word operations and
moves of owning List handles. Let `k,l` be directory lengths, `a,c` local array
cardinalities, `b` the number of bitmap containers, `n` total cardinality, and
`W=1024`. All bounds below are worst-case unless stated otherwise.

| Operation | Time |
|---|---|
| Empty construction, length, move | O(1) |
| Membership | O(log(k+1)+log(a+1)) for arrays; O(log(k+1)) for bitmaps |
| Minimum, maximum | O(log(a+1)) for arrays; O(W) for bitmaps |
| Successor, predecessor | O(log(k+1)+log(a+1)) for arrays; O(log(k+1)+W) for bitmaps |
| Rank, select | O(k+log(a+1)) for arrays; O(k+W) for bitmaps |
| Existing array insertion/removal | O(log(k+1)+a+1), including shifts/growth |
| Existing bitmap insertion/removal without conversion | O(log(k+1)) |
| Promotion/demotion | Additional O(W+a+1) |
| New/removed directory entry | Additional O(k+1) shifts/growth |
| Sorted snapshot | O(k+n+W*b+1) time, O(n+1) output space |
| Clear/destruction | O(k+1) container destruction/deallocation work |

Directory combination adds O(k+l+1) to the following local costs:

| Local pair | Union | Intersection |
|---|---|---|
| Array/array | O(a+c+1), plus O(W) if promoted | O(a+c+1) |
| Array/bitmap | O(W+a) | O(a+1) |
| Bitmap/bitmap | O(W), including normalization | O(W), including normalization |

Unmatched union containers are deep-copied; unmatched intersection containers
are skipped. List growth during output append is amortized constant per element,
so the complete merge has the stated worst-case linear total work. Repeated
updates across the threshold can convert every time; there is no amortized
constant conversion claim.

Logical payload is two bytes per array member or 8192 bytes per bitmap, plus
container metadata. Actual storage is O(C + sum(A_i) + W*b + 1), where C is
retained directory capacity and A_i are retained array capacities. Removal
retains array/directory capacity; promotion, demotion and clear release the
inactive storage. Thus historical capacity and metadata can dominate tiny
sets; the threshold does not promise exact minimum allocated bytes.
Copies preserve List capacities: copying costs O(C + sum(A_i) + W*b + 1)
time/space as a conservative allocation-inclusive bound. Union/intersection
have an O(k+l+P+Q+1) time and extra-space upper bound where P,Q are input
payload capacities. Intermediate conversion storage is O(W+a+1).

## Stdlib overlap and validation

Inspected Mojo 1.1.0's collections exports, `BitSet`, `List`, and bit helpers at
the pinned source revision in references. Stdlib `BitSet[size]` is an inline,
compile-time-sized dense set; stdlib `Set` supplies general hashed membership.
This type uses safe owning Lists and scalar `pop_count` / `count_trailing_zeros`.
It has no foreign runtime dependency and allocates no intervening empty ID
ranges. Tests need no ignored source checkout.

Run `pixi run test-roaring-bitmap` and `pixi run example-roaring-bitmap`.
Durable tests check 4096/4097 transitions in both directions, full 65536-member
containers, empty/singleton and duplicate behavior, bit/key boundaries, the
maximum UInt32, independent copies/snapshots/moves, all representation pairs,
commutativity and self operations. A Boolean model checks 36 distribution
pairs exhaustively over one whole container; seed 20261004 drives 30000 updates
across widely separated prefixes. Representation invariants are checked too.
