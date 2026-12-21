# Implement a one-to-one bidirectional map

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue1. Deliver a BiMap that supports lookup by either key.
Use names and numeric IDs in the example. Demonstrate duplicate rejection,
renaming one side and removal through the other. Keep both directions
unambiguous even when the key types coincide.

- Inspect HashMap and any landed MultiIndex work. Reuse shared storage and
  transactional update rules only where they fit two unique indexes.
  Accept independent key types and hash/equality policies. Define insert,
  reverse lookup, replacement, removal, len and clear. Distinguish inserting
  the same pair from a left, right or cross-pair conflict. Keep indexed keys
  immutable through borrowed results.
- State and test the inverse invariant. Preflight collisions and ensure every
  recoverable failure preserves both old mappings. Track origin and lifetime
  across rehash, erasure and reuse. Avoid copying both tables per mutation.
  Aim for expected amortized O(1) updates and expected O(1) lookup with
  suitable hash distributions, O(n) space. Account for resize, key costs
  and collision worst cases independently.
- Mirror a deterministic operation trace in two Mojo Dict values. Also derive
  the inverse afresh from a flat pair list to catch correlated model bugs.
  Compare against Boost.Bimap with two unordered unique sides and matched
  replacement semantics. Compare content in canonical order after each step.
- Exercise identical key types, owned strings, forced collisions, resizes,
  replacement into an occupied key, missing deletion and churn. Count
  destruction and check old pairs survive failed updates. Benchmark lookup
  in each direction and memory per pair. Keep ordinary operations serial.
