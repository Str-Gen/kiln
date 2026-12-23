# B06 · hash multiset

HashMultiSet[K] stores one representative per equality class with
positive multiplicity. Hash and equality must remain stable and equal
keys hash alike. Empty construction, len (total occurrences) and
distinct (live classes) take O(1). insert consumes one key and raises
unchanged for Int total or capacity overflow. count and erase_all
return zero on absence. erase_one returns false on absence. Both erases
borrow the key. No views escape.

Only positive frequencies are stored. Removing the last occurrence
deletes the entry, and the total tracks the sum by the same increment
or decrement. HashMap linear probing gives expected constant point
cost under uniform hashing, amortized for insertion. With u unique
keys and t tombstones a probe takes O(1+u+t) worst case and a rebuild
O(C+u²) for capacity C under collisions. Retained space and copy are
O(1+C), move O(1), plus key operations. Frequency changes are scalar
and touch at most one class. Native tests compare collections/counter.mojo
and a sorted expanded List under constant hashing.

[Boost replay and timings](references.md#b06)
