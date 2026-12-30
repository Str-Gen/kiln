# B10 · handle heap

HandleHeap[T,arity] is a min-heap for a pure stable strict weak <
and fixed arity ≥2. Ties are arbitrary. push consumes a key and
returns a StableHandle. update consumes its replacement. erase and
pop transfer keys out. peek copies the minimum. Empty peek/pop and
foreign or stale handle updates and erases raise without changing
the heap. contains is false on invalid handles. insert, minimum,
extract_min and delete are the textbook names for push, peek, pop and
erase. decrease_key is an update that rejects a greater key.

A fresh ArcPointer token serves as the generation at each push.
Every swap rewrites both back pointers. Validate the position and
identity against this heap before mutation. Tokens survive heap moves,
cannot be recycled while referenced and retain no key. Removal
moves the last entry into the hole and retires the old token.
A violation with the parent implies none with the children by prior
heap order. Otherwise descend via the smallest child. Thus each
repair follows one path (CLRS fourth edition chapter 6), O(a log_a(n+1))
comparisons for arity a, constant scratch. Push is amortized logarithmic
for fixed a with linear List growth spikes. Peek, len, construction,
move and membership are constant time. Add element costs. Space is
retained List capacity plus live and outstanding tokens. Serial
dependent swaps preserve identity. Tests compare a linear minimum,
back pointers and collections/binary_heap.mojo with negated keys.

[Boost replay and timings](references.md#b10)
