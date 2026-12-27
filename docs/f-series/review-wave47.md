# F185–F188 · Typed segments

[API](../variant-collection.md) · [Panel](../references.md#boostpolycollection-typed-segments) · [Driver](../../benchmarks/variant_collection.mojo)

## Representation and lifetime

Map the variadic type list to a tuple of ordinary lists. A static
index identifies the exact list type. Rebinding that reference is
checked at specialization. Spans retain the list interior origin.
A standard variant can store a choice in one slot. Separate lists
make each segment contiguous and allow independent growth. Dispatch
once per type at compile time. No run-time discriminator is stored
for each row.

During stable removal the prefix before the output cursor contains
exactly the previous survivors in order. With trivial copies and
destruction, write the candidate and advance only for a survivor.
For nontrivial values swap each survivor into the first hole.
The suffix then owns exactly the rejected values and shrinking drops
them once. Extraction consumes one original list at a time and
appends to two initially empty lists in order.

## Checks

All 606,304 fields matched Boost and ordinary lists across 8,192
collections. The reference uses typed algorithms for total and
match count. Its two stable subsequences come from per-segment
iteration. Tests also cover all 256 masks on an eight-element
segment, repeated types, a five-segment collection, capture order,
deep copying, reuse and destruction of both sides of an extraction.

Compile probes reject an invalidated borrow, mutation through a
read-only owner, a wrong alternative, a mismatched predicate, a
missing callback and a copy with move-only records.

## Timing

Median nanoseconds for 4,096 records, AMD Threadripper PRO 9955WX
CPU 3. The second and third alternatives use 64-bit and 32-bit
integers. Three runs, two warmup and seven timed batches per run.
All 1,680 timed checksums agreed over five lengths and both builds.

| Operation | Boost | First Kiln | Final Kiln |
|---|---:|---:|---:|
| Generate and append | 8,783 | 4,837 | 4,875 |
| Sum the middle segment | 285 | 268 | 270 |
| Sum all values via visitors | 436 | 836 | 839 |
| Copy, remove and release | 3,543 | 5,198 | 4,336 |

The direct Mojo segment loops also took 839 ns for the full sum.
Copying only survivors to a new collection took 3,913 ns. The
trivial-value compaction path saved 862 ns over swap-based removal.
Boost led both the full sum and the copy-and-remove workload.
