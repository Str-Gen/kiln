# Packed Boolean results

The [nullable column example](../examples/tribool.mojo) filters rows
with missing observations. The [blocked Bloom example](../examples/blocked_bloom.mojo)
uses a candidate mask to skip exact string lookups. A missing observation
and a possible match have different meanings. The first uses two
[DynamicBitSet](dynamic-bitset.md) planes, the second only one.

## Three-valued logic

`TriBool` has three states, `false_value`, `true_value` and `unknown`.
`TriBool.from_bool(b)` creates a known state. `value_or(fallback)` makes
the choice for an unknown explicit. `==` tests state identity, so two
unknowns compare equal. `logical_equal` returns unknown if either operand
is unknown. It complements exclusive-or. All scalar operations use O(1)
time and space and leave their arguments intact.

| x | y | x AND y | x OR y | x XOR y | logical equality |
|---|---|---|---|---|---|
| F | F | F | F | F | T |
| F | T | F | T | T | F |
| T | T | T | T | F | T |
| F | ? | F | ? | ? | ? |
| T | ? | ? | T | ? | ? |
| ? | ? | ? | ? | ? | ? |

All four operations commute. `~` exchanges F and T, leaving ? alone.
The scalar and column operators `&`, `|`, `^` and `~` evaluate eagerly.

### Owned columns

`TriBoolColumn(size=0, fill=TriBool.unknown)` creates a fixed-size
column. Negative or unrepresentable sizes fail. The span constructor
packs scalar observations in groups of 32 using two Boolean SIMD masks
and a scalar tail. `from_masks(truth,valid)` takes equal-length planes,
clears truth bits where validity is zero, and copies both results.
`truth_mask()` and `validity_mask()` return independent copies. The
column neither retains an input borrow nor lends out its storage.

Write n for the number of rows and k = ceil(n/64) for the words per
plane. Logical bits follow increasing row indices from the low bit.
For the truth plane T and validity plane V maintain T ⊆ V and zero
padding. Then F = T XOR V is exactly the known-false set.

- AND uses T = T₁ ∩ T₂ and V = T ∪ F₁ ∪ F₂.
- OR uses T = T₁ ∪ T₂ and V = T ∪ (V₁ ∩ V₂).
- XOR and equality compare truth bits only on V = V₁ ∩ V₂.
- Negation preserves V and uses F as the new T.

These identities give the table above one bit at a time and preserve
the subset and padding invariants. Each full word group reads both
inputs before writing the new independent output. An incomplete group
uses individual words. A SIMD load needs only UInt64 alignment.

| Operation | Contract | Worst-case cost |
|---|---|---|
| `len`, `get(i)`, `set(i,x)` | Require 0 ≤ i < n for indexing. Invalid updates leave the column intact. | O(1) time and space |
| Fill, copy, import or export masks | Empty is valid. Truth and validity must have equal lengths. | O(1+k) work and output |
| Pack scalar span | Borrow any span, including empty. | O(1+n) time, O(1+k) output |
| `count[w](x)`, `any()`, `all()` | Count exact states. OR of empty gives F and AND gives T. An unresolved reduction gives ?. | O(1+k) work and O(w) or O(1) scratch |
| `logical_and[w]`, `logical_or[w]`, `logical_xor[w]`, `logical_equal[w]`, `logical_not[w]` | Equal lengths for binary operations. Aliasing is fine. Empty gives empty. | O(1+k) work and output plus O(w) scratch |

Widths count words and can be 1 (default), 2, 4 or 8. The operators use
width one. The pinned stdlib supplies `Bool` and `BitSet` for known values.
Tests compare these directly and use a separate truth table for missing data.

## Blocked Bloom membership

`BlockedBloomFilter[Policy,probes](bits,seed=0)` keeps all probes for a
key in a **single** UInt64 word. This trades the widely distributed
probes in [BloomFilter](blue1/bloom_filter.md) for a single data-word
lookup. Expect different false-positive rates. For exact membership use
a `Set`, or confirm positive results with an exact query.

The `BloomHash` trait supplies a copyable, deinitializable `Key` type
and a pure static `digest(key) -> UInt64`. Equivalent keys must have
identical digests. The default `UInt64BloomHash` returns its input.
`BloomHashOf[T]` delegates to `hash` for copyable hashable keys. Maintain
a stable hash domain and key interpretation across all operations, including
combinations. A seed alone cannot make arbitrary hash state portable.
Filters borrow keys and retain only the seed and packed words.

Let B = ceil(bits/64) and p = probes. Require 1 ≤ bits ≤ Int.max − 63
and a compile-time p from 1 through 9, default 4. `capacity()` is
64B bits. Repeated positions are legal. For digest z form the 128-bit
product of (z XOR seed) with `0x9E3779B97F4A7C15`. XOR its halves and
set the low bit to obtain h. The upper half of h·B is a word index in
[0,B) because h < 2⁶⁴. From the low half of h·`0xF1357AEA2E62A9C5`
take p six-bit fields at shifts 6, 12, …, 6p. Each selects one bit
in that word. This matches the [one-block reference layout](references.md#checked-values-and-packed-mask-panels).

SIMD groups compute both halves of the mixer with four packed 32-by-32
products per key, propagating carries in base 2³². For B < 2³² two
more products suffice for routing. Larger B uses full 128-bit routing.
A grouped insert applies masks in input order, so keys colliding in a
word never lose each other's bits. A grouped query gathers the routed
words, compares the masked bits and packs one hit bit per key. A lane
group always divides a 64-bit result word. The tail uses individual keys.
Widths 1 (default), 2, 4, 8 and 16 count keys or words.

| Operation | Result or mutation | Worst-case bounds excluding hash cost |
|---|---|---|
| Construct or copy | Zeroed or independent storage | O(B) time and space |
| `capacity()` | Actual bit budget | O(1) time and space |
| `insert(x)`, `may_contain(x)` | Set all probe bits or check that all are set | O(p) work, O(1) scratch |
| `insert_many[w](keys)` | Set bits for every key. Empty has no effect. | O(1+np) work, O(w) scratch |
| `may_contain_many[w](keys)` | New bitset of n candidates in order, empty for an empty batch | O(1+np) work, O(w) scratch plus O(1+ceil(n/64)) output |
| `occupied[w]()`, `blocks()`, `clear()` | Count set bits, copy the B words in order, or reset all bits in place | O(B) work, respectively O(w), O(B), O(1) additional space |
| `merged[w](other)`, `intersected[w](other)` | Borrow compatible inputs and return a new OR or AND filter | O(B) work and output with O(w) scratch |

Each insert or query also pays for one digest per key. Both combination
operations require the same static type, seed and capacity. They allow
self-combination. A fresh or cleared filter rejects all keys. Inserts only
set bits, so inserted keys pass until clear. OR preserves all keys from
either filter. AND preserves every shared key, but can still admit other
keys. No operation deletes an individual key. Call `occupied` for a bit
count, never for a distinct-key count.

Run `pixi run test-tribool` and `pixi run test-blocked-bloom`, or the
corresponding `example-tribool` and `example-blocked-bloom` tasks. See the
[wave review](f-series/review-wave07.md) for exact word comparisons,
false-positive counts and timings.
