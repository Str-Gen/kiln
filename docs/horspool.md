# Compiled byte search

Run `pixi run example-horspool` for [a frame and UTF-8 example](../examples/horspool.mojo).
`HorspoolPattern(pattern)` snapshots a UInt8 span or the bytes of a
StringSpan. Lists, strings and literals convert directly. Length is in
bytes and takes constant time. Copies own independent storage. The
256-byte inline table is fixed size, so moves take constant time.

`find_first(corpus, start=0)` borrows either representation, returns
an Optional[Int] relative to the supplied view and retains no references.
It never changes either input. Offsets outside 0 through n return None,
including negative offsets. For valid offsets the empty pattern matches
at start, even in an empty corpus or within a UTF-8 encoding. Other
patterns return the first match at or after start, or None. There is no
normalization, case folding or special treatment of zero or high bytes.

## Invariant and bounds

For length m, each byte's shift is its distance from the last position
to its rightmost occurrence strictly before that position, default m,
capped at 255. Initialize all slots and visit the prefix left to right.
At a failed window the byte under its last position would have to
appear that distance earlier for a smaller advance to match. All
strictly smaller positive advances are therefore impossible. Capping
only shortens a safe shift. For nonempty patterns every shift is in
[1,m]. Check remaining length before subtraction. Advancing from at
most n−m by at most m stays within n.

Plain Horspool can take Θ(nm) work for n much larger than m, for example
a single b followed by many a bytes against all a. Charge the final-byte
checks to distinct starts. Budget n−start more byte comparisons for
suffix verification. Finish the current window before switching, so
the overrun is at most m. After a mismatch apply the proven shift and
hand the first remaining candidate and its entire suffix to
[Kiln KMP](kmp.md) exactly once. Earlier starts have all been excluded.
KMP uses the prefix invariant of CLRS, third edition §32.4. No overlap
with the preceding window can be missed.

Construction and copying take O(m+256) work and storage, including m
owned bytes. The table stores no corpus data. For fixed width, search
takes O(n−start+m+1) worst-case work and O(1) scratch unless it needs
KMP. On fallback that call also compiles a fresh KMP pattern in O(m)
time, with m extra bytes and m Int prefix entries, discarded on return.
Even a reused pattern can pay this cost on each adversarial search.
Allocation requires representable buffer sizes and available memory.
The linear worst case for construction plus one search is optimal for
arbitrary bytes, since copying the pattern and ruling out a match can
require reading both inputs in full.

`find_first[simd_width_of[UInt8]()](corpus)` verifies backward in
complete unaligned byte blocks before finishing the leading fragment
one byte at a time. Charge all lanes even on mismatch. The scalar
default is width one. Use a positive power of two. Temporary vector
storage is O(width) bytes. All paths are single-threaded.

Run `pixi run test-horspool`. The tests use a byte-by-byte model and
KMP for all binary strings of lengths 0–5 against lengths 0–7 at every
valid start. They exercise offset views, mutations, capped distances,
periodicity and a measured handoff to KMP. Pinned StringSpan.find agrees
for valid byte starts including interior UTF-8 bytes. Its negative
indices count from the end, while this API rejects them. See the
[Boost trace](references.md#boostalgorithm-horspool) and
[performance results](algorithm-benchmarks.md#horspool).
