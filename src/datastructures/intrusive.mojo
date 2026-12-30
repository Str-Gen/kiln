"""Intrusive lists and queues over caller-owned, fixed record spans."""
from std.collections import Array, MutSpan
from std.sys import size_of
from .bounds import _ascending


enum HookError(Equatable, ImplicitlyCopyable, Writable):
    """Rejected binding or edit. All links and payloads stay unchanged."""

    case already_bound
    case invalid_group
    case invalid_index
    case already_linked
    case wrong_owner
    case invalid_range
    case overlap


# A free hook belongs to no view. A bound hook is available for insertion.
# Within each list, -1 is the end in either direction.
comptime _FREE = -2
comptime _END = -1


def _position(index: Int) -> Optional[Int]:
    if index < 0:
        return None
    return index


def _check_hook[h: Int, n: Int]():
    comptime assert 0 <= h < n, "invalid intrusive hook"


@fieldwise_init
struct _Link(ImplicitlyCopyable):
    var group: Int
    var prev: Int
    var following: Int


@fieldwise_init
struct _Head(ImplicitlyCopyable):
    var first: Int
    var last: Int
    var count: Int


struct ListNode[T: Movable & Deinitable, hooks: Int = 1](Movable):
    """One owned payload with a fixed number of independent list hooks.

    Store records in a stable order while a view is alive. Use only
    the view to change membership and access payloads during that time.
    """

    var value: Self.T
    var _links: Array[_Link, Self.hooks]

    def __init__(out self, var value: Self.T):
        """Move in a payload and initialize all hooks as unbound."""
        comptime assert Self.hooks > 0, "positive intrusive hook count required"
        self.value = value^
        self._links = {fill = _Link(_FREE, _END, _END)}

    def linked[hook: Int = 0](self) -> Bool:
        """Test membership on one hook in constant time."""
        _check_hook[hook, Self.hooks]()
        return self._links[hook].group >= 0


struct IntrusiveLists[T: Movable & Deinitable, hooks: Int, o: MutOrigin](
    Movable
):
    """Borrow a fixed record span for a set of independently ordered lists.

    Each hook can belong to one group at a time. Indices are local
    to this span. Keep records in place and use the view exclusively
    until it drops. No edit copies, moves or destroys a payload.
    All operations take O(1) time unless a different bound is given.
    """

    var _nodes: MutSpan[ListNode[Self.T, Self.hooks], Self.o]
    var _heads: List[_Head]
    var _groups: Int

    def __init__(
        out self,
        records: MutSpan[ListNode[Self.T, Self.hooks], Self.o],
        groups: Int = 1,
    ) raises HookError:
        """Bind disjoint records. Use O(groups * hooks) header storage.

        Setup and teardown together take O((records + groups) * hooks).
        Check existing bindings before claiming any record.
        """
        comptime assert Self.hooks > 0, "positive intrusive hook count required"
        if groups <= 0 or groups > Int.max // size_of[_Head]() // Self.hooks:
            raise HookError.invalid_group
        for i in range(len(records)):
            if records[i]._links[0].group != _FREE:
                raise HookError.already_bound
        self._nodes = records
        self._heads = List[_Head](
            length=groups * Self.hooks, fill=_Head(_END, _END, 0)
        )
        self._groups = groups
        for i in range(len(self._nodes)):
            comptime for h in range(Self.hooks):
                self._nodes[i]._links[h].group = _END

    def __init__(out self, *, deinit move: Self):
        self._nodes = move._nodes
        self._heads = move._heads^
        self._groups = move._groups

    def __deinit__(deinit self):
        for i in range(len(self._nodes)):
            comptime for h in range(Self.hooks):
                self._nodes[i]._links[h] = _Link(_FREE, _END, _END)

    @inline(.always)
    def _head[h: Int](self, group: Int) raises HookError -> Int:
        _check_hook[h, Self.hooks]()
        if group < 0 or group >= self._groups:
            raise HookError.invalid_group
        return group * Self.hooks + h

    @inline(.always)
    def _index(self, i: Int) raises HookError:
        if i < 0 or i >= len(self._nodes):
            raise HookError.invalid_index

    @inline(.always)
    def _member[h: Int](self, group: Int, i: Int) raises HookError:
        self._index(i)
        if self._nodes[i]._links[h].group != group:
            raise HookError.wrong_owner

    def value(self, i: Int) raises HookError -> ref[Self.o] Self.T:
        """Borrow a payload by record index, including detached records."""
        self._index(i)
        return self._nodes[i].value

    def owner[hook: Int = 0](self, i: Int) raises HookError -> Optional[Int]:
        """Return the group of a record or None when detached."""
        _check_hook[hook, Self.hooks]()
        self._index(i)
        return _position(self._nodes[i]._links[hook].group)

    def size[hook: Int = 0](self, group: Int) raises HookError -> Int:
        """Return the number of records on one list."""
        return self._heads[self._head[hook](group)].count

    def first[
        hook: Int = 0
    ](self, group: Int) raises HookError -> Optional[Int]:
        """Return the first record index or None for an empty list."""
        return _position(self._heads[self._head[hook](group)].first)

    def last[hook: Int = 0](self, group: Int) raises HookError -> Optional[Int]:
        """Return the last record index or None for an empty list."""
        return _position(self._heads[self._head[hook](group)].last)

    def before[
        hook: Int = 0
    ](self, group: Int, i: Int) raises HookError -> Optional[Int]:
        """Return the preceding record on this list, if present."""
        _ = self._head[hook](group)
        self._member[hook](group, i)
        return _position(self._nodes[i]._links[hook].prev)

    def after[
        hook: Int = 0
    ](self, group: Int, i: Int) raises HookError -> Optional[Int]:
        """Return the following record on this list, if present."""
        _ = self._head[hook](group)
        self._member[hook](group, i)
        return _position(self._nodes[i]._links[hook].following)

    @inline(.always)
    def _join[h: Int](mut self, k: Int, left: Int, right: Int):
        # Connect two endpoints. The absent neighbor denotes a list end.
        if left == _END:
            self._heads[k].first = right
        else:
            self._nodes[left]._links[h].following = right
        if right == _END:
            self._heads[k].last = left
        else:
            self._nodes[right]._links[h].prev = left

    def _attach[
        h: Int
    ](mut self, k: Int, pos: Int, start: Int, tail: Int, count: Int):
        var prev = (
            self._heads[k].last if pos
            == _END else self._nodes[pos]._links[h].prev
        )
        self._join[h](k, prev, start)
        self._join[h](k, tail, pos)
        self._heads[k].count += count

    @inline(.always)
    def _insert[
        h: Int
    ](mut self, k: Int, group: Int, pos: Int, i: Int) raises HookError:
        self._index(i)
        if self._nodes[i]._links[h].group != _END:
            raise HookError.already_linked
        # A single record needs no endpoint walk. Fill both links
        # and update each neighbor or the corresponding list end.
        var left = (
            self._heads[k].last if pos
            == _END else self._nodes[pos]._links[h].prev
        )
        self._nodes[i]._links[h] = _Link(group, left, pos)
        if left == _END:
            self._heads[k].first = i
        else:
            self._nodes[left]._links[h].following = i
        if pos == _END:
            self._heads[k].last = i
        else:
            self._nodes[pos]._links[h].prev = i
        self._heads[k].count += 1

    def insert_before[
        hook: Int = 0
    ](mut self, group: Int, pos: Int, i: Int) raises HookError:
        """Insert detached record i immediately before member pos."""
        var k = self._head[hook](group)
        self._member[hook](group, pos)
        self._insert[hook](k, group, pos, i)

    def push_back[hook: Int = 0](mut self, group: Int, i: Int) raises HookError:
        """Append a detached record."""
        var k = self._head[hook](group)
        self._insert[hook](k, group, _END, i)

    def push_front[
        hook: Int = 0
    ](mut self, group: Int, i: Int) raises HookError:
        """Prepend a detached record."""
        var k = self._head[hook](group)
        var pos = self._heads[k].first
        self._insert[hook](k, group, pos, i)

    def unlink[hook: Int = 0](mut self, group: Int, i: Int) raises HookError:
        """Detach a member. Its other hooks and payload stay in place."""
        var k = self._head[hook](group)
        self._member[hook](group, i)
        var link = self._nodes[i]._links[hook]
        self._join[hook](k, link.prev, link.following)
        self._heads[k].count -= 1
        self._nodes[i]._links[hook] = _Link(_END, _END, _END)

    def clear[hook: Int = 0](mut self, group: Int) raises HookError:
        """Detach every member of one list in O(size + 1) time."""
        var k = self._head[hook](group)
        if self._heads[k].count == len(self._nodes):
            # Every record belongs here. Walk storage in address order.
            for i in range(len(self._nodes)):
                self._nodes[i]._links[hook] = _Link(_END, _END, _END)
        else:
            var i = self._heads[k].first
            while i != _END:
                var following = self._nodes[i]._links[hook].following
                self._nodes[i]._links[hook] = _Link(_END, _END, _END)
                i = following
        self._heads[k] = _Head(_END, _END, 0)

    def reverse[hook: Int = 0](mut self, group: Int) raises HookError:
        """Reverse one list in O(size+1) time and constant scratch.

        Validate the group before any edit. Leave empty lists, all
        payloads, other hooks and record identities unchanged.
        """
        var k = self._head[hook](group)
        var head = self._heads[k]
        if head.count < 2:
            return
        var i = head.first
        while i != _END:
            ref link = self._nodes[i]._links[hook]
            var next = link.following
            link.following = link.prev
            link.prev = next
            i = next
        self._heads[k] = _Head(head.last, head.first, head.count)

    def rotate[
        hook: Int = 0
    ](mut self, group: Int, steps: Int = 1) raises HookError:
        """Rotate right for positive steps, left for negative steps.

        Check group first. Keep records and all other hooks in place,
        including on empty lists. For normalized right shift r and
        size n, use O(1+min(r,n-r)) time and constant scratch.
        """
        var k = self._head[hook](group)
        var head = self._heads[k]
        if head.count < 2:
            return
        var right = steps % head.count
        if right < 0:
            right += head.count
        if right == 0:
            return
        var left = head.count - right
        var pivot: Int
        if right <= left:
            pivot = head.last
            for _ in range(1, right):
                pivot = self._nodes[pivot]._links[hook].prev
        else:
            pivot = head.first
            for _ in range(left):
                pivot = self._nodes[pivot]._links[hook].following
        var last = self._nodes[pivot]._links[hook].prev
        self._join[hook](k, head.last, head.first)
        self._join[hook](k, _END, pivot)
        self._join[hook](k, last, _END)

    def _merge_runs[
        h: Int, transfer: Bool
    ](
        mut self,
        k: Int,
        group: Int,
        var tail: Int,
        var left: Int,
        left_stop: Int,
        var right: Int,
        right_stop: Int,
        less: Some[def(Self.T, Self.T) -> Bool],
    ) -> Int:
        # Append two half-open runs to the finished prefix. Save
        # each successor before the old links can be overwritten.
        while left != left_stop or right != right_stop:
            var i: Int
            if left == left_stop or (
                right != right_stop
                and less(self._nodes[right].value, self._nodes[left].value)
            ):
                i = right
                right = self._nodes[i]._links[h].following
                comptime if transfer:
                    self._nodes[i]._links[h].group = group
            else:
                i = left
                left = self._nodes[i]._links[h].following
            self._join[h](k, tail, i)
            tail = i
        return tail

    def merge[
        hook: Int = 0
    ](
        mut self,
        target: Int,
        source: Int,
        *,
        less: Some[def(Self.T, Self.T) -> Bool],
    ) raises HookError:
        """Stably transfer a sorted source into a sorted target.

        Require a common nonraising strict weak ordering. Check both
        groups first. Equal groups or an empty source do nothing.
        Use O(1+m+n) work, constant scratch and no payload moves.
        """
        var k = self._head[hook](target)
        var s = self._head[hook](source)
        if k == s or not self._heads[s].count:
            return
        var a = self._heads[k]
        var b = self._heads[s]
        var last = self._merge_runs[hook, True](
            k, target, _END, a.first, _END, b.first, _END, less
        )
        self._join[hook](k, last, _END)
        self._heads[k].count = a.count + b.count
        self._heads[s] = _Head(_END, _END, 0)

    def merge[
        hook: Int = 0
    ](mut self, target: Int, source: Int) raises HookError where conforms_to(
        Self.T, Comparable
    ):
        """Merge ascending lists with the same checks, effects and bounds."""
        self.merge[hook](target, source, less=_ascending[Self.T])

    def _run_stop[
        h: Int
    ](self, var i: Int, less: Some[def(Self.T, Self.T) -> Bool]) -> Int:
        # First record of the next strictly separated run.
        while True:
            var j = self._nodes[i]._links[h].following
            if j == _END or less(self._nodes[j].value, self._nodes[i].value):
                return j
            i = j

    def _descending[
        h: Int
    ](
        mut self, k: Int, middle: Int, less: Some[def(Self.T, Self.T) -> Bool]
    ) -> Bool:
        # The first maximal ascending run must contain only ties.
        var head = self._heads[k]
        var last = self._nodes[middle]._links[h].prev
        if head.first != last and less(
            self._nodes[head.first].value, self._nodes[last].value
        ):
            return False
        # The first boundary is a strict drop. Check for any later
        # rise before editing a link.
        var i = middle
        while i != head.last:
            var j = self._nodes[i]._links[h].following
            if less(self._nodes[i].value, self._nodes[j].value):
                return False
            i = j

        # Every remaining nondecreasing run is an equivalence class.
        # Prepend each class as a unit so ties retain their order.
        self._join[h](k, last, _END)
        var prefix = head.first
        var start = middle
        while start != _END:
            var stop = self._run_stop[h](start, less)
            var end = (
                head.last if stop == _END else self._nodes[stop]._links[h].prev
            )
            self._join[h](k, end, prefix)
            prefix = start
            start = stop
        self._join[h](k, _END, prefix)
        return True

    def sort[
        hook: Int = 0
    ](
        mut self, group: Int, *, less: Some[def(Self.T, Self.T) -> Bool]
    ) raises HookError:
        """Stable natural merge sort using constant scratch and no moves.

        Require a nonraising strict weak ordering. Check group first.
        Leave all owners, payloads and other hooks in place. For n
        records in r runs use O(1+n log(r+1)) work. Both monotone
        orders take linear time. Empty lists are valid.
        """
        var k = self._head[hook](group)
        if self._heads[k].count < 2:
            return
        var initial = True
        while True:
            var start = self._heads[k].first
            var tail = _END
            while start != _END:
                var middle = self._run_stop[hook](start, less)
                if middle == _END:
                    # An unpaired final run still has its original tail.
                    if tail == _END:
                        return
                    self._join[hook](k, tail, start)
                    break
                if initial:
                    initial = False
                    if self._descending[hook](k, middle, less):
                        return
                var stop = self._run_stop[hook](middle, less)
                var single_pair = tail == _END and stop == _END
                tail = self._merge_runs[hook, False](
                    k, group, tail, start, middle, middle, stop, less
                )
                if stop == _END:
                    self._join[hook](k, tail, _END)
                    if single_pair:
                        return
                start = stop

    def sort[
        hook: Int = 0
    ](mut self, group: Int) raises HookError where conforms_to(
        Self.T, Comparable
    ):
        """Sort ascending with the same checks, stability and bounds."""
        self.sort[hook](group, less=_ascending[Self.T])

    def splice_before[
        hook: Int = 0
    ](
        mut self,
        target: Int,
        pos: Optional[Int],
        source: Int,
        start: Optional[Int],
        count: Int,
    ) raises HookError:
        """Move count members from start before pos in O(count + 1) time.

        None denotes the end. Reject a destination within the moved run.
        Validate all positions even for an empty move. A destination just
        after this run in the same list leaves the order unchanged.
        """
        var src = self._head[hook](source)
        var dst = self._head[hook](target)
        if count < 0 or count > self._heads[src].count:
            raise HookError.invalid_range
        var next_pos = _END
        if pos:
            next_pos = pos.value()
            self._member[hook](target, next_pos)
        var first = _END
        if start:
            first = start.value()
            self._member[hook](source, first)
        if count == 0:
            return
        var i = first
        var tail = _END
        # A prefix fits by the count check. With distinct groups no
        # position can overlap it, so ownership can change on this pass.
        var prefix = src != dst and first == self._heads[src].first
        if prefix:
            for _ in range(count):
                self._nodes[i]._links[hook].group = target
                tail = i
                i = self._nodes[i]._links[hook].following
        else:
            for _ in range(count):
                if i == _END:
                    raise HookError.invalid_range
                if i == next_pos:
                    raise HookError.overlap
                tail = i
                i = self._nodes[i]._links[hook].following
        if src == dst and next_pos == i:
            return
        var left = self._nodes[first]._links[hook].prev
        self._join[hook](src, left, i)
        self._heads[src].count -= count
        if src != dst and not prefix:
            var current = first
            for _ in range(count):
                self._nodes[current]._links[hook].group = target
                current = self._nodes[current]._links[hook].following
        self._attach[hook](dst, next_pos, first, tail, count)


# One next index suffices. Detached and bound is distinct from an
# unbound record (_FREE) and from a linked tail (_END).
comptime _DETACHED = -3


struct QueueNode[T: Movable & Deinitable](Movable):
    """Caller-owned payload and a single forward hook."""

    var value: Self.T
    var _next: Int

    def __init__(out self, var value: Self.T):
        """Move in a payload with its hook initially unbound."""
        self.value = value^
        self._next = _FREE

    def linked(self) -> Bool:
        """Test membership in constant time, including at the tail."""
        return self._next >= _END


struct IntrusiveQueue[T: Movable & Deinitable, o: MutOrigin](Movable, Sized):
    """Borrow a fixed record span for a singly linked queue.

    Keep records in place and use the view exclusively until it drops.
    All indices are local to the span. No allocation, payload movement
    or payload copying. Operations take O(1) time unless noted.
    """

    var _nodes: MutSpan[QueueNode[Self.T], Self.o]
    var _head: _Head

    def __init__(
        out self, records: MutSpan[QueueNode[Self.T], Self.o]
    ) raises HookError:
        """Claim every record after checking the whole span in O(n+1) time."""
        for i in range(len(records)):
            if records[i]._next != _FREE:
                raise HookError.already_bound
        self._nodes = records
        self._head = _Head(_END, _END, 0)
        for i in range(len(records)):
            self._nodes[i]._next = _DETACHED

    def __init__(out self, *, deinit move: Self):
        self._nodes = move._nodes
        self._head = move._head

    def __deinit__(deinit self):
        """Release all hooks, linked or detached, in O(n+1) time."""
        for i in range(len(self._nodes)):
            self._nodes[i]._next = _FREE

    def __len__(self) -> Int:
        """Return the number of linked records."""
        return self._head.count

    @inline(.always)
    def _index(self, i: Int) raises HookError:
        if i < 0 or i >= len(self._nodes):
            raise HookError.invalid_index

    def _detached(self, i: Int) raises HookError:
        self._index(i)
        if self._nodes[i]._next != _DETACHED:
            raise HookError.already_linked

    def value(self, i: Int) raises HookError -> ref[Self.o] Self.T:
        """Borrow any payload by its record index."""
        self._index(i)
        return self._nodes[i].value

    def first(self) -> Optional[Int]:
        """Return the head index or None for an empty queue."""
        return _position(self._head.first)

    def last(self) -> Optional[Int]:
        """Return the cached tail index or None for an empty queue."""
        return _position(self._head.last)

    def after(self, i: Int) raises HookError -> Optional[Int]:
        """Return the following index or None for the tail."""
        self._index(i)
        if not self._nodes[i].linked():
            raise HookError.wrong_owner
        return _position(self._nodes[i]._next)

    def push_back(mut self, i: Int) raises HookError:
        """Append a detached record."""
        self._detached(i)
        if len(self):
            self._nodes[self._head.last]._next = i
        else:
            self._head.first = i
        self._nodes[i]._next = _END
        self._head.last = i
        self._head.count += 1

    def push_front(mut self, i: Int) raises HookError:
        """Prepend a detached record."""
        self._detached(i)
        self._nodes[i]._next = self._head.first
        if not len(self):
            self._head.last = i
        self._head.first = i
        self._head.count += 1

    def pop_front(mut self) -> Optional[Int]:
        """Detach and return the head index or None for an empty queue."""
        var i = self._head.first
        if i == _END:
            return None
        self._head.first = self._nodes[i]._next
        self._nodes[i]._next = _DETACHED
        self._head.count -= 1
        if not len(self):
            self._head.last = _END
        return i

    def enqueue(mut self, i: Int) raises HookError:
        """Append a detached record. Textbook name for push_back."""
        self.push_back(i)

    def dequeue(mut self) -> Optional[Int]:
        """Detach the head and return its index. Textbook name for pop_front."""
        return self.pop_front()

    def erase_after(mut self, i: Int) raises HookError -> Optional[Int]:
        """Detach and return the next index or None after the tail."""
        var next_pos = self.after(i)
        if next_pos:
            var j = next_pos.value()
            self._nodes[i]._next = self._nodes[j]._next
            self._nodes[j]._next = _DETACHED
            self._head.count -= 1
            if j == self._head.last:
                self._head.last = i
        return next_pos

    def clear(mut self):
        """Detach every queued record in O(len(self)+1) time."""
        var i = self._head.first
        while i != _END:
            var following = self._nodes[i]._next
            self._nodes[i]._next = _DETACHED
            i = following
        self._head = _Head(_END, _END, 0)
