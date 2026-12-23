# B02 · bounded string

BoundedString[N] stores arbitrary bytes, including NUL, with no terminator
or UTF-8 validation. Construction, copying and moving cost O(N) with
inline storage. Negative capacity fails compilation, zero is valid.
len, capacity and checked byte indexing take constant time. All intervals
are half-open with 0 ≤ start ≤ stop ≤ length. Invalid indices or growth
past N raise before mutation. Empty edits are allowed.

append borrows a byte span and copies it in O(1+m) for m bytes.
replace(start,stop,data) shifts the suffix backward on growth, forward
on shrinkage and leaves it alone on equal lengths. Each source byte
is read before overwrite. O(1+m+suffix) time and constant scratch,
including erase with m=0. Use replace_slice(start,stop,first,last)
for aliases. It snapshots the original source interval in O(N) space
and time. slice returns an independent string of the same capacity.
No borrowed output escapes. The stdlib memmove primitive handles overlap within the initialized array.
Tests compare stdlib List edits and String.as_bytes (collections/string/string.mojo).

[Boost replay and timings](references.md#b02)
