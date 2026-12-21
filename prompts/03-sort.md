# Implement stable integer sorting by key

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Deliver an idiomatic in-place sort for UInt32 values
and records projected to UInt32 keys, followed by Int32 keys. Preserve the
relative order of equal keys. Demonstrate sorting records by a field with
one short call and no user-defined trait required for ordinary projections.

- Start with stable least-significant-digit radix passes. Derive the number
  of passes at compile time. Normalize signed keys without overflowing.
  Reuse prefix-offset logic if it avoids extra allocations. Check ownership
  of temporary records and initialization of every destination. State how
  frequently a projection runs and require a deterministic key.
- Target O(ceil(w/r) × (n + 2^r)) work and O(n + 2^r) scratch for w key bits
  and r bits per pass. Explain fixed-width linearity. Bound any small-input
  comparison fallback. Distinguish in-place API mutation from scratch usage.
- Put direct differential tests against Mojo sort[stable=True] in the default
  suite. Use the same input and projection on independent copies. Compare
  every key and original row ID. With unstable stdlib sort and Boost.Sort
  spreadsort integer_sort check key order and permutation only. Compare
  stability separately against a stable Boost sort when available.
- Exercise empty, singleton, sorted, reversed, all equal, few unique,
  nearly sorted, skewed and uniform data, signed extrema, subspans with
  guards, owned payloads and a captured projection. Count passes and moves.
- Measure scalar and SIMD key extraction, histogram generation and scatter.
  Preserve duplicate counts and stable order. If large arrays benefit from
  parallelism, use bounded block histograms and deterministic offsets in
  original block order. Include their memory cost and test budgets 1, 2 and 4.
  Report stdlib and Boost timings with stability differences visible.
