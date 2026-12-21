# Implement a fixed-capacity vector

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue1. Implement StaticVector[T, N] with inline storage for
at most N live elements. Inspect SmallVector first. Reuse safe storage logic
where the ownership invariants match. Preserve SmallVector's spill behavior.
No heap allocation for vector storage, including on overflow. Elements may
own their own allocations.

- Support construction, len, capacity, indexing, iteration, append, pop,
  clear, insert and indexed removal. Use conventional Mojo names, checked
  bounds and origin-tracked borrows. Keep the initialized prefix exactly
  [0, len). Require copying only on copy operations. Specify rejected
  insertion semantics for moved arguments. Include a way to avoid losing
  a move-only value when full. Reject negative N at compile time. Support N=0.
- Target O(1) indexing, append, pop and capacity checks, O(n-i) shifts
  plus O(1) for position i, O(n) destruction of nontrivial live values and
  O(N) inline space. Account for inline move and initialization costs.
- Mirror deterministic operation traces into a stdlib List. Enforce capacity
  only in the model and compare length, order and returned elements after
  every operation. Use Array for overlapping fixed-size indexing semantics.
  Compare legal traces to Boost.Container static_vector. Check overflow
  separately under an explicit checked policy. Never invoke undefined behavior.
- Test zero, one and full capacity, invalid indices, repeated clear and reuse,
  strings, move-only sentinels, copy independence, destructor accounting,
  view lifetime and rejection without mutation. Include a compile-fail
  fixture for a stale borrow outside default positive test discovery.
- Keep operations single-threaded. Only optimize contiguous shifts for types
  with proven relocation and overlap safety. Compare scalar and optimized
  paths around lane boundaries. Avoid unsafe triviality claims.
