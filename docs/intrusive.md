# Intrusive lists and queues

[One list](../examples/intrusive_lists.mojo) · [Splicing](../examples/intrusive_splice.mojo) · [Two orderings](../examples/intrusive_hooks.mojo) · [Queue](../examples/intrusive_queue.mojo) · [Review](f-series/review-wave35.md)

## Ownership

Put a payload in a `ListNode[T]` or `QueueNode[T]`. Build the record
array or list first. A view borrows a mutable span and updates the
links embedded in those records. It never relocates or destroys the
payloads. For example, an application can keep its own jobs in
storage order and process them in priority or arrival order.

```mojo
from std.collections import Span
from datastructures import IntrusiveLists, ListNode


def main() raises:
    var jobs = [ListNode(String("mail")), ListNode(String("index"))]
    var lists = IntrusiveLists(Span(jobs), 2)
    lists.push_back(0, 0)
    lists.push_back(0, 1)
    lists.splice_before(1, None, 0, 1, 1)
    print(lists.value(lists.first(1).value()))  # index
```

Keep the backing storage alive and in place until the view drops.
Use the view exclusively. Do not reorder or replace the records
through an alias. `value(i)` borrows the payload even while its
record is detached. A view can move. It cannot be copied. Dropping
it releases all hooks, including those still linked. Nodes are
then available for another view. Accessing a node after the last
use of a view can already observe this cleanup.

Indices start at zero in the supplied span. They identify positions,
so using the same number in another span refers to that other span's
record. A second view cannot claim overlapping records. Invalid
indices, group numbers, duplicate links and attempts to edit a
member through the wrong group raise `HookError` before any change.

## Doubly linked lists

`IntrusiveLists(Span(records), groups)` gives each hook the specified
positive number of lists. The default is one. For example,
`ListNode[Job, 2]` gives each job two independent hooks.
`lists.push_back[1](0, i)` appends i to group zero on the second
hook. All list operations default to hook zero. Each hook belongs
to at most one group. Hook numbers are checked at compile time.

- `owner(i)` returns the group or `None`. `size(group)` returns the
  count. `first` and `last` return optional indices. `before(group, i)`
  and `after(group, i)` take a member and return its optional neighbor.
- `push_front(group, i)`, `push_back(group, i)` and
  `insert_before(group, pos, i)` insert a detached record.
  `unlink(group, i)` detaches only the designated hook.
- `splice_before(target, pos, source, start, count)` moves a consecutive
  run in the same view and hook. `None` denotes an end position.
  Both positions must be valid even when count is zero. Reject negative
  or overlong ranges and a destination inside the run. A position just
  after the run leaves the order unchanged. The run takes O(count+1)
  time to validate and, when needed, to change membership.
- `clear(group)` detaches the members in O(size+1) time.

The other edits and queries in this list cost O(1). For n records, h hooks
and g groups, the headers use O(gh) space. Binding takes
O((n+g)h) time and release O(nh+1). Each embedded hook holds
three integers. There is no per-edit allocation.

## Singly linked queue

`IntrusiveQueue(Span(records))` over `QueueNode[T]` uses one
integer per record plus a fixed-size header. Binding and release
each take O(n+1) time without allocating. Use `len`, `first`,
`last`, `after(i)` and `value(i)` to inspect it. `push_front(i)` and
`push_back(i)` add a detached record. `pop_front()` and
`erase_after(i)` return the removed index or `None` when no such
element exists. `enqueue(i)` and `dequeue()` are the textbook names
for `push_back` and `pop_front`. `erase_after` requires a linked predecessor.
Each operation costs O(1). `clear()` detaches all queued records
in O(len+1) time.

For a sequence that owns the nodes and accepts growth, see
[LinkedDeque](addressable-storage.md) and [ForwardList](forward-list.md).

## F393 · Reverse a list

`view.reverse[hook](group)` reverses one group's record order,
defaulting to hook zero. Empty and single-member lists are
unchanged. An invalid group raises `HookError.invalid_group`
before any changes. Every record index, address, payload,
group assignment and other hook survives. A saved neighbor
position still identifies the same record, but its neighbors
can change. No payload move, allocation or destruction occurs.

Follow the old successor of every visited member, exchanging
predecessor and successor in that hook. Every old edge is
therefore present in reverse. Exchange the endpoints to finish.
For n members use O(1+n) time and O(1) scratch.

## F394 · Rotate a list

`view.rotate[hook](group, steps=1)` rotates right for positive
steps and left for negative steps. One step puts the last record
first. Every Int is valid, including its minimum. No rotation
is needed for zero, a multiple of the size, an empty list or a
singleton. Validate the group before any edit. An invalid group
raises `HookError.invalid_group`. The hook defaults to zero.
Payloads, indices, addresses, owners and other hooks remain
unchanged. Only neighbors and endpoints can change.

Reduce the distance modulo the size n without negating the
original value. For normalized right distance r, walk to the
cut from the nearer endpoint, close the old ends and open at
the cut. Each of the two runs retains its order. This takes
O(1+min(r,n−r)) time and O(1) space for a nonempty list and
constant time and space for an empty one.

## F395 · Merge two ordered lists

`view.merge[hook](target, source, less=before)` transfers all
source members to the target in stable sorted order. Both lists
must be sorted by the same nonraising strict weak ordering on
borrowed payloads. Do not edit the lists or sort keys during
comparison. Omit `less` to use ascending order on Comparable
payloads. Hook zero is the default.

Validate target then source even for an empty list. An invalid
group raises `HookError.invalid_group` before any comparison.
Merging a list into itself or from an empty source does nothing.
If target is empty, source members retain their order. Otherwise
take the smaller front, preferring the target on ties. The
result prefix stays sorted and every remaining record compares
no earlier than its last member. All transferred records report
the target group and the original source becomes empty.

No payload moves or allocation. Saved indices and addresses
remain valid. Neighbors and owners on this hook can change.
Other hooks are untouched. For m and n members, use O(1+m+n)
time with at most max(0,m+n−1) comparisons and O(1) scratch.
Sorted input is a precondition. The method does not check it.

## F396 · Sort one linked list

`view.sort[hook](group, less=before)` stably orders one list by
a nonraising strict weak ordering on borrowed payloads. Keep
the keys and list fixed during comparison. Omit the comparator
for ascending Comparable values. The hook defaults to zero.
Check the group before any comparisons. An invalid group raises
`HookError.invalid_group`. Empty and single-member lists are
unchanged. No nodes are detached, moved, allocated or destroyed.
All indices, addresses, owners and other hooks remain valid.
Neighbors and endpoints can change.

The algorithm walks maximal nondecreasing runs. Each pass merges
adjacent pairs using the same stable comparison rule as F395,
leaving an odd final run in place. Each run stays in original
order among ties. The number of runs falls to at most half,
rounded up, and the final pass leaves one ordered list. No
recursion or buffer is needed. With r initial runs among n
records use O(1+n log(r+1)) worst-case work and O(1) scratch,
including a linear scan for an already sorted group.

For a nonincreasing input there is a linear shortcut. A first
ascending run with distinct endpoint keys excludes this case.
Otherwise check for a later rise before changing any links.
With no rise, each nondecreasing run consists entirely of ties.
Prepend whole runs, preserving their internal order. Both
monotone orders take linear time, with at most 2n comparisons.
