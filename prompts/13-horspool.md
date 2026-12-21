# Add reusable Boyer–Moore–Horspool byte search

Use the Kiln working agreement below or read prompts/shared.md in the repo.
Default host is blue0. Add a reusable compiled pattern for finding the first
occurrence of a byte sequence. Align API names and empty-pattern behavior
with KMPPattern. Show matching a binary delimiter across a borrowed slice
and searching UTF-8 text with byte offsets.

- Own the pattern and a compact 256-entry shift table. Borrow the corpus.
  Define start offsets, missing matches, empty inputs and invalid offsets.
  Treat zero bytes and bytes above 127 as ordinary data. Prevent subtraction
  underflow on short corpora and overflow when advancing the search window.
- Explain the safe shift invariant, O(m+256) preprocessing and storage,
  and O(nm) worst case of plain Horspool. Bound verification work with a
  linear budget and switch to Kiln KMP on the remaining possible starts
  to guarantee O(n+m+1) total worst-case work. Prove the transition skips
  no candidate. Report the fallback's extra memory and compilation cost.
- Compare valid text directly with Mojo StringSpan.find using matched byte
  indices. Use an independent byte-by-byte model for arbitrary binary data
  and check KMP agreement. Compare Boost.Algorithm boyer_moore_horspool
  with unsigned bytes. Normalize end iterators and empty matches explicitly.
- Exhaust short binary strings. Cover periodic near misses, repeated suffixes,
  forced fallback, nonzero offsets, multibyte text, mutated pattern sources
  and matches at the last possible byte. Try SIMD verification within valid
  spans, including tails and unaligned windows. Measure single-use and
  reused patterns separately on random, repetitive and natural-text data.
