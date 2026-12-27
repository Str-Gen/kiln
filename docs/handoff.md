# Single-producer handoff and bounded reservations

Choose the delivery guarantee first.

| Need | API | Under pressure |
|---|---|---|
| Deliver accepted items in order | [`spsc_queue[T](capacity)`](../examples/spsc_queue.mojo) | A full queue returns the rejected value |
| Transfer a prefix | [`push_many` and `pop_many`](../examples/spsc_batch.mojo) | Return the count transferred |
| Show the most recent reading | [`spsc_value[T]()`](../examples/spsc_value.mojo) | A new value replaces an unread one |
| Share an unsigned limit | [`BoundedCounter`](../examples/bounded_counter.mojo) | Reject an oversized claim or add up to the limit |

## Ownership

Each channel returns two movable, noncopyable handles. Give one
to the producer and one to the consumer. Use each handle from
one worker at a time. Never duplicate a handle through its
implementation fields. The caller must ensure a payload can
safely cross workers and be destroyed on either side. Move-only
payloads work. References inside a transferred value still need
their own synchronization and a sufficiently long lifetime.

The channel starts no workers. The last handle releases the
shared storage and unread values. Dropping the sender lets the
receiver drain a queue. An empty result gives no indication
whether a sender still exists. Supply separate termination or
cancellation when needed. No operation waits for the other end
to make space or deliver an item.

## FIFO

Capacity must be positive and the allocation of `capacity+1`
slots must fit, including alignment. The element must occupy
storage. Invalid sizes raise `HandoffError.invalid_capacity`.
Allocation failure follows the standard allocator. After
construction, the ring itself makes no further allocations.

`push(value^)` consumes a value. It returns `None` on success
and the original value on rejection. `pop()` takes the oldest
item or returns `None`. `writable()` and `readable()` are snapshots
from the corresponding side. The other end can increase the
reported availability immediately. `capacity()` is fixed.

`push_many(items)` copies the fitting prefix of a borrowed span,
so it requires `Copyable`. `pop_many(dst)` moves the readable
prefix over initialized destinations. Both stop at the shorter
length, transfer in order, and leave the rest untouched. The
whole batch advances one index once. Scalar calls cost O(1)
and batches of k values cost O(1+k) with O(1) scratch, plus
element operations. Destruction visits the remaining live values.

## Latest value

Start empty. `publish(value^)` exchanges a private slot for the
shared slot, releasing any superseded reading. `take()` returns
the latest unread value at the successful exchange. A second
take without another publication returns `None`. Three slots
suffice regardless of how far ahead the publisher gets.

## Bounded counter

Copies share the same count. Construct with a `UInt64` limit
and optional `initial=`, default zero. Reject a larger initial
count with `HandoffError.invalid_initial`. `load()` reads it.
`try_reserve(n)` returns the old count if the whole addition fits
and `None` otherwise. `release(n)` returns false on underflow.
Both default to one. `fetch_add_saturating(n)` adds as much as
fits and returns the old count. A zero-sized operation is valid.
Offsets are unique for positive reservations without release.
After any release offsets can repeat. The counter tracks a total
and cannot manage the lifetimes of individual slots.

Both latest-value updates and counter updates can retry on
contention. Each attempt costs O(1) plus payload operations.
See the [memory-ordering argument and tests](f-series/review-wave41.md)
and [Boost comparison](references.md#boostlockfree-and-boostatomic-handoff).
