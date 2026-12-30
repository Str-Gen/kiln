# Owning pointers in a sequence or sorted map

Use an [owning circular buffer](pointer-ring.md) for bounded storage
with rotation and explicit recovery of displaced objects.

[Sequence](../examples/pointer_vector.mojo) · [Transfer](../examples/pointer_transfer.mojo) · [Clone](../examples/pointer_clone.mojo) · [Map](../examples/pointer_map.mojo) · [Review](f-series/review-wave36.md)

Keep a resource at one address while changing its position, moving
it to another container or handing ownership back to a caller.
Each value starts in a standard `OwnedPointer[T]`. The containers
store the owners and lend direct references to the payloads. A
payload only needs `Deinitable`. Even an object initialized in place
without a move constructor can stay there.

`PointerVector[T]` and `PointerMap[K, T]` are movable. Moving an
owner transfers the duty to destroy its value. Dropping the container
destroys all remaining values. End interior borrows before moving or
editing the container. A stable address gives no permission to keep
a reference after the owner has been released.

## By position

`adopt(owner^)` appends in amortized constant time. `insert(i, owner^)`
places an element before zero-based index i or at the end. `v[i]`
borrows the element. `replace(i, owner^)` returns the old owner and
leaves the new one at i. `extract(i)` removes the element and gives
back its owner. Reads and replacements take constant time. Interior
insertions and removals can shift a linear number of owners.

`target.transfer(at, source, start, stop)` places the half-open
range `[start, stop)` before `at`, which may equal `len(target)`.
The two vectors must be distinct. Empty ranges are valid. Both
sequences retain their relative order outside the range, and the
moved elements arrive in order.

```mojo
from std.memory import OwnedPointer
from datastructures import PointerVector


def main() raises:
    var pending = PointerVector[Int]()
    var active = PointerVector[Int]()
    for job in range(5):
        pending.adopt(OwnedPointer(job))
    active.transfer(0, pending, 1, 4)
    var first = active.extract(0)
    print(first[], len(active), len(pending))  # 1 2 2
```

Moving the whole source into an empty vector takes constant time.
Otherwise the worst case is linear in the combined length, with
constant scratch space beyond destination growth.

Use `clone_with(clone)` to build a new vector. The function receives
each borrowed value in order and returns a fresh `OwnedPointer[T]`.
This takes linear time and space plus callback costs. A failing
callback releases all completed clones and propagates the error.
The source stays intact. External callback effects are visible.

## By key

`PointerMap[K, T]` stores movable, comparable keys in sorted order.
Use a pure strict weak ordering. Two keys are equivalent if neither
is less than the other. On duplicate insertion the stored key and
owner are unchanged.

- `insert(key^, owner^)` consumes the key. It returns `None` on
  success and the incoming owner on a duplicate.
- `key in m` tests presence. `m[key]` borrows the payload.
  `key_at(i)` borrows the key at sorted position i.
- `replace(key, owner^)` returns the old owner. `extract(key)`
  removes and returns the owner or returns `None` on a miss.

`len` and indexed key access take constant time. Searching,
replacement, insertion and removal use O(log(n+1)) comparisons.
Inserting and removing may move O(n) keys and owners.

## Errors

An invalid index, range or excessive transfer size raises
`PointerContainerError` before changing either container. A missing
key on lookup or replacement raises `missing_key`. A consuming
argument is surrendered even when an operation raises. Check bounds
or membership first when the caller must keep the owner on failure.
