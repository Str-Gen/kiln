# StaticVector

Run `pixi run example-static-vector` to insert a task in the middle of
a fixed work list and recover the next task when the list is full.
`StaticVector[T, N]` owns at most N elements inline. N is a nonnegative
compile-time Int, including zero. T needs `Movable & Deinitable`.
Elements can own memory. Vector storage never allocates or spills, even
on rejection. For a growing sequence use [SmallVector](small-vector.md).

## Contract and invariant

Exactly slots [0,n) in aligned `MaybeUninit[Array[T,N]]` contain live
values. No operation reads an unused slot. The vector derives its address
when accessed, so moving the owner also relocates its inline elements.
Finish using references, spans and iterators before structural mutation,
owner move or destruction. A mutable reference can replace an element.
All operations run on the calling thread.

| Operation | Worst-case cost | Effect |
|---|---|---|
| `StaticVector[T,N]()` | O(1) | Empty, no element construction or zeroing of the array |
| `len(v)`, `v.capacity()` | O(1) | Live length n, fixed capacity N |
| `v[i]` | O(1) | Borrow slot i with the receiver's mutability, raise outside [0,n) |
| `v.span()`, `for x in v` | O(1) setup | Borrow the live prefix, including empty. Direct iteration takes O(n+1) and borrows each element |
| `v.append(x)` | O(1) | Consume x, raise if full |
| `v.try_append(x)` | O(1) | Consume x, return it in an Optional if full, otherwise return None |
| `v.insert(i,x)` | O(1+n−i) | Consume x and open a slot at i, raise if full or i outside [0,n] |
| `v.pop()`, `v.pop(i)` | O(1) last, O(1+n−i) indexed | Transfer the selected value out, shift later values left. Raise on empty or i outside [0,n) |
| `v.clear()`, destruction | O(n+1) | Destroy all live elements once. Clear allows immediate reuse |
| `v.copy()`, `v^` | O(n+1) element work | Copy requires Copyable and follows T's copy semantics. Move transfers ownership and consumes the source |

Rejected operations preserve the entire vector. Raising append and insert
destroy a transferred argument on error. Use `try_append` to recover an
owned value, or check position and capacity before moving into insert.
Zero capacity is always full. End operations need one slot at most.
Insertion moves the suffix back to front into the free space, leaving
exactly i empty. Removal takes i first and walks forward into that gap.
The final slot becomes unused. A non-raising move transfers each shifted
value exactly once between slots. Copy and owner move process only the
initialized prefix. With constant-cost T operations the table follows
by counting those slots. Include T's own resource and lifecycle costs.
Storage is O(N+1) per owner with O(1) auxiliary slots. Materializing an
owner reserves the entire inline footprint, which can be significant on
the stack. CLRS fourth edition §§10.1 and 16.4 provide the array and
dynamic table background.

## Borrowing and validation

Mojo 1.3's stdlib Span iterator requires Copyable. Copyable elements use
that iterator and support generic `Iterable` callers. A separate direct
`for` iterator returns references to move-only values. Neither path copies
elements. The span, both iterators and subscript all use the vector's
interior element origin, like List indexing. `SmallVector` embeds this
vector and transfers the prefix in order into a reserved List on spill.

Run `pixi run test-static-vector` and `pixi run test-small-vector`.
The native suite mirrors 16,000 operations into List, checks all shifts
of a full 67-element vector against Array, and verifies copies, zero-sized
and aligned elements, move counts, destruction by ID and rejected ownership.
For the compile-fail checks run each command separately. The diagnostics
must identify an invalidated interior reference and a negative capacity,
respectively.

```sh
pixi run --locked mojo build -I src tests/compile_fail/static_vector_stale.mojo
pixi run --locked mojo build -I src tests/compile_fail/static_vector_negative.mojo
```

## Shift measurements

Use the [single-thread protocol](references.md#single-thread-measurements)
and [Boost settings](references.md#boostcontainer-static-vector).
Each sample begins with integers 0 through n−1 in capacity 4097, so storage
is 32,776 inline bytes plus metadata, or the same reserved payload in
stdlib List. Time repeated insertion of the repetition number at zero
followed by indexed pop at zero. Use a compiler memory barrier on the
container between those calls. Sum removed values and the final contents.
There is no random input, growth or auxiliary buffer. For the scalar
variant move one slot at a time with take and write, backward then forward.
Kiln delegates to `unsafe_uninit_move_n[overlapping=True]`. This uses
memmove for trivially movable elements, directional moves otherwise.
Mojo's exclusivity checker requires an untracked destination for this
single internal call, just as in List. No such origin escapes the helper.

Use n = 0, 1, 3–5, 7–9, 15–17, 63–65, 257 and 4096,
`max(512, min(500000, 2097152 // (n+1)))` pairs. Also time 500,000 end
append/pop pairs for n = 0 and 4096. Selected median ns per pair (min–max)
follow. All checksums agreed. Inspecting the optimized binaries with
`objdump -d` showed calls to memmove even for the explicit scalar loops
on both hosts. At eight elements the AMD median was higher with the stdlib
primitive despite both binaries using memmove. The implementation uses
the primitive for its overlap and element-lifecycle rules.

| CPU | n, operation | Scalar | Kiln | List | Boost |
|---|---|---|---|---|---|
| Intel | 0 end | 0.79 (0.79–0.79) | 0.79 (0.79–0.79) | 0.43 (0.43–0.45) | 0.98 (0.97–1.01) |
| Intel | 7 front | 20.07 (20.06–20.11) | 20.07 (20.05–20.85) | 19.21 (19.19–19.43) | 23.62 (22.94–24.39) |
| Intel | 8 front | 15.46 (15.43–15.71) | 15.46 (15.25–15.74) | 9.14 (7.87–9.82) | 23.45 (23.38–23.75) |
| Intel | 9 front | 21.82 (21.81–21.84) | 21.90 (21.81–21.94) | 22.68 (22.56–22.72) | 24.96 (24.90–29.93) |
| Intel | 4096 front | 581 (580–584) | 581 (580–584) | 595 (593–601) | 582 (581–586) |
| AMD | 0 end | 0.62 (0.62–0.63) | 0.62 (0.62–0.63) | 0.38 (0.38–0.40) | 0.38 (0.37–0.41) |
| AMD | 7 front | 6.30 (6.30–6.30) | 6.34 (6.29–6.39) | 5.55 (5.55–5.56) | 5.73 (5.64–5.74) |
| AMD | 8 front | 6.44 (6.39–6.54) | 7.70 (7.66–7.75) | 4.30 (4.26–4.79) | 6.00 (5.96–6.06) |
| AMD | 9 front | 6.46 (6.39–6.52) | 7.64 (6.30–7.79) | 6.20 (6.11–6.21) | 7.57 (7.54–7.62) |
| AMD | 4096 front | 338 (331–352) | 336 (333–347) | 369 (354–373) | 329 (323–364) |
