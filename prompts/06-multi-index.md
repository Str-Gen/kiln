# Build one record store with two consistent indexes

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue1. Implement one owned record collection with a unique
hashed primary key and an ordered nonunique secondary key. Start with a
short example of jobs found by ID and iterated over a priority range.
Constrain only the projected keys. Keep the record itself free from unrelated
comparison or hash requirements.

- Audit HashMap, OrderedMap, OrderedMultiSet and existing tree traversal APIs.
  Identify missing lower-bound or successor support early. Store each payload
  once. Use stable internal IDs or equivalent indirection. Specify duplicate
  tie order and reuse behavior. Prevent uncontrolled writes to indexed fields.
  Offer insert, lookup, erase, replace, len and ordered range iteration.
  Track borrow origins and define invalidation on mutation.
- Write the two-way invariant before implementation. Each live record has
  exactly one entry in each index, and each entry points to the right live
  record with matching keys. Preflight conflicts. Guarantee rollback on
  recoverable update failures. Document what happens to owned arguments.
  Include replacements that change both keys and failed replacements that
  would violate uniqueness. Never rebuild all indexes on every mutation.
- Aim for expected O(1) primary lookup under stated hash assumptions,
  O(log n) ordered updates plus hash work, O(log n + k) reporting k matches,
  and O(n) storage. Include rehash and adversarial collision costs. Verify
  that iterating k results avoids k separate root searches.
- Use stdlib Dict for point lookup and an independently sorted List for
  secondary results after every operation. Compare normalized traces against
  Boost.MultiIndex hashed_unique and ordered_non_unique on identical records.
  Compare duplicate groups as multisets if tie semantics differ, then test
  Kiln's advertised order separately. Cover constant hashes, repeated keys,
  stale IDs, erase and reinsert, empty ranges, owned strings, growth and
  deterministic mixed-operation stress. Count live and destroyed payloads.
- Keep ordinary operations serial. Consider portable SIMD only for dense
  metadata probes with a safe scalar fallback. Measure lookup, updates,
  range traversal and memory per live record separately.
