# Add a fixed-capacity overwriting circular buffer

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue1. Implement a double-ended CircularBuffer for a rolling
history. Show retaining the last three events and recovering the evicted
event. Preserve the existing BoundedQueue contract that rejects overflow.

- Inspect Mojo Deque and Kiln's inline-storage code first. Support len,
  capacity, append, appendleft, pop, popleft, indexed access, clear and
  logical-order iteration. Full insertion displaces the opposite end.
  Specify how the caller obtains the displaced value, including at capacity
  zero. Keep ownership explicit for move-only elements. Avoid per-update
  allocation or growth after construction.
- Prove the logical-to-physical mapping for arbitrary capacities, including
  non-powers of two. Keep exactly the live slots initialized. Avoid zero
  divisors and overflowing index sums. Target O(1) end operations and
  random access, O(n) traversal and clear, and O(capacity) storage.
- Replay a seeded mixed trace against stdlib Deque, matching its bounded
  policy where equivalent and explicitly modeling eviction otherwise.
  Check every returned value and logical sequence against a separate
  Boost.CircularBuffer trace, recording the old opposite end before eviction.
  Test empty pops, capacities 0, 1, 3 and 17, both wrap directions, alternating
  ends, repeated clear, strings, destructor counts and borrow invalidation.
- Keep mutations serial. If exposing contiguous chunks, return at most two
  origin-tracked spans and verify their concatenation after every wrap.
  Measure bulk copy in chunks separately from single-element operations.
  Optimize only when element lifetimes and overlap permit it.
