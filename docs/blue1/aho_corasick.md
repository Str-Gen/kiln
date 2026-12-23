# D82 · Aho–Corasick byte matching

[Example](../../examples/aho_corasick.mojo) · [Native contracts](../../tests/test_aho_corasick.mojo)

`AhoCorasick(patterns)` compiles a List of byte Lists. IDs are
the original zero-based positions, even for equal patterns.
`len(matcher)` includes duplicates. Later input mutation cannot
affect the machine. Empty dictionaries match nothing.

* `find_all(text)` borrows a List or immutable Span and returns
  a detached List of `PatternMatch` records. Each has a
  `pattern_id` and absolute half-open byte offsets `start` and
  `end`. Include overlaps. Order by increasing end, then
  decreasing pattern length, then increasing ID.
* `scanner()` returns an independent `AhoScanner`. Its
  `feed(chunk)` borrows a List or immutable Span and emits
  the new records only. Concatenating the results gives the
  same sequence as scanning all chunks at once. No chunk
  storage is retained. `offset()` counts consumed bytes.
* Empty patterns match every boundary. The **first** feed
  emits boundary zero, even on an empty chunk. Later empty
  chunks emit nothing. Call `feed([])` for a stream without
  bytes. `reset()` restores the initial position and boundary.
  Copy a scanner to fork a stream, including its initial
  boundary state. Compiled states are shared and immutable.

Reject an unrepresentable transition arena, absolute offset
or per-feed output array. Checked errors preserve scanner state.

## Correctness and cost

Each trie state records its incoming byte, depth, sparse child
list and the original IDs ending exactly here in input order.
The root represents the empty prefix. A failure link gives the
longest strict suffix present in the trie. Root children fail
to root. For a deeper child labeled b, start at its parent's
failure state, try b, and follow failure links until a transition
exists or root fails. Removing b from any candidate strict suffix
leaves a strict suffix of the parent. Testing those prefixes from
longest to shortest therefore selects the required link. FIFO
order ensures those links are already known. The output link
selects the nearest terminal on that failure chain, or −1.
No list of inherited matches is copied.

The same fallback rule during scanning maintains the longest
trie prefix ending at the consumed boundary. Emit its own IDs
then follow output links. Every terminal suffix occurs once and
links strictly decrease depth. Only root emits depth zero. All
chunks share this invariant and the absolute consumed count.
Update the scanner only after successful result construction.
This extends the prefix-function reasoning of CLRS fourth
edition chapter 32 to the set of all dictionary prefixes.

Let S count input pattern bytes, P patterns, V distinct prefix
states including root, B text bytes and M matches. Each child
lookup checks at most 256 links. During scanning, a successful
transition increases depth by one and every fallback decreases
it. This bounds all fallback steps by B from a fresh start, or
B plus starting depth for an isolated feed. Each visited output
link produces at least one match. A fresh scan takes O(1+B+M)
time, constant working state plus O(M+1) output. For many chunks
add constant overhead per feed. Forking can repeat the cost of a
deep fallback separately in each fork.

Compilation takes O(1+S+P) time for fixed alphabet. For the
failure-link phase, charge each edge to one pattern containing
it. Along any single pattern path the depth of the failure
target increases by at most one per edge. Every failed step
toward root consumes a decrease. Summing those nonnegative
costs along all patterns bounds even the work on shared paths.
Geometric arena growth and terminal lists cost O(V+P) in
aggregate. The FIFO uses O(V) scratch. Storage and last-owner
destruction cost O(V+P). Copying the machine or scanner,
creating a scanner, reset and offset or length queries cost
O(1). The pinned stdlib supplies List, Span and ArcPointer.
Fixed-size record and state buffers guard byte counts before
doubling. Actual memory must be available. Dense output can
reach P(B+1), including duplicates, even on a tiny automaton.

## Checks

Six native cases compare per-ID offsets with separate KMP
searches and stable end/start ordering. Include all 255 binary
texts through length seven and every nonempty-piece partition
with empty feeds interleaved, 128 generated dictionaries with
seed 8201, forks surviving the compiler object's lifetime,
reset and offset overflow. On repeated bytes check the entire
output chain for 129 nested patterns. Also exercise a 65,537-byte
pattern, all possible next bytes, duplicates, empty needles and
an empty dictionary. No vector assumption is made across
state-dependent transitions.
