# Alignment and bounded storage

[Offsets](../examples/alignment.mojo) · [Borrowed bytes](../examples/aligned_subspan.mojo) · [Typed buffer](../examples/aligned_buffer.mojo) · [Arena](../examples/aligned_arena.mojo) · [Review](f-series/review-wave37.md)

See also [typed windows, checked layouts and reusable scratch](aligned-scratch.md).

Choose `aligned_subspan` for a record in existing storage. Use
`AlignedBuffer` when a whole array needs a specific base address
alignment. An `AlignedArena` holds many short-lived byte records
in one allocation.

## Offsets and subspans

An alignment a must be a positive power of two in bytes. Given
a nonnegative `Int` offset x, `checked_align_down(x, a)` returns
the preceding multiple including x and `checked_align_up(x, a)`
the following multiple including x. `alignment_padding(x, a)` is
the distance to the latter. The distance may fit even when the
aligned offset would overflow.

All three accept a `SIMD[DType.int64, w]` and one shared alignment.
Reject the whole group if any lane is negative or upward alignment
overflows. The functions take constant time per scalar or fixed
width. Invalid arguments raise `AlignmentError.invalid_alignment`,
`negative` or `overflow` in that order.

`aligned_subspan(bytes, count, a)` borrows exactly count bytes at the
first aligned address in a byte span. It uses the actual address,
including any offset in a parent buffer. The result retains the
original mutability and lifetime. Even a zero-length request needs
space for its padding. Negative counts raise `negative`. Insufficient
space raises `no_space`. The operation takes O(1) time without
allocation or mutation.

## Owned elements

`AlignedBuffer[T, a]` stores a fixed number of movable, destructible
values of positive size. The compile-time alignment must be at least
the natural alignment of T. The base is aligned to a. Consecutive
elements have the normal stride for T.

```mojo
from datastructures import AlignedBuffer


def main() raises:
    def square(i: Int) -> Int:
        return i * i

    var row = AlignedBuffer[Int, 64](17, init_with=square)
    print(row.span()[16])  # 256
```

Use `init_with` for a non-raising function or `try_init_with` for one
that can raise. Both call the function in index order starting at
zero. Empty buffers make no calls. A failure destroys the initialized
prefix, releases the allocation and propagates the error. Other
callback effects remain visible. A negative count or a byte size
that cannot fit with alignment padding fails before allocation.
Allocation failure itself follows the standard allocator's abort
policy.

`len` counts elements and `span()` borrows all of them, writable
on a mutable buffer. These take constant time. End borrows before
moving or dropping the buffer. Moving transfers ownership in O(1).
Initialization and destruction take O(n+1) plus user operations.
Storage is O(n+1) for a fixed element type and alignment.

## Bounded arena

`AlignedArena[64](capacity)` starts with a zeroed allocation and
an empty prefix. Its base alignment defaults to 64 bytes.
`reserve(count, a)` consumes padding followed by count bytes and
returns the absolute byte offset in the allocation. A request can
specify a larger alignment than the base. Zero count still consumes
padding. `len(arena)` includes padding, `remaining()` reports unused
capacity and `span()` lends the used prefix. All these operations
take constant time.

Save `len(arena)` before a group of allocations. `rewind(mark)`
discards and zeros everything since that mark. It accepts any byte
offset from zero through the current used count. An out-of-range
mark raises `invalid_mark`. End borrows before changing the cursor.
Offsets into a discarded suffix cease to identify live records.
Failed requests leave the cursor and contents unchanged.

An arena takes O(capacity+1) time and space to initialize and
O(discarded bytes + 1) time to rewind. It never grows.
