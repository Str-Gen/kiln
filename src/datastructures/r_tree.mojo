"""Dynamic scalar quadratic R-tree. See docs/r-tree.md for full contracts."""
from std.collections import Array
from std.memory import bitcast
from std.sys import size_of
from .ball_tree import Point
from .hash_map import HashMap
from .priority_queue import PriorityQueue
from ._box_distance import _Squared

comptime _MAX = bitcast[DType.float64](UInt64(0x7FEFFFFFFFFFFFFF))


@fieldwise_init
struct Box[D: Int](Copyable, Movable):
    """Closed Cartesian Float64 bounds; degenerate axes are allowed.

    Fields are owned. validate() and tree inputs reject nonfinite or reversed
    bounds. Other geometry methods require valid boxes and cost O(D) time.
    """

    var low: Array[Float64, Self.D]
    var high: Array[Float64, Self.D]

    def validate(self) raises:
        """O(D), no mutation; raise Error for invalid bounds, require D>0."""
        comptime assert Self.D > 0, "dimension must be positive"
        for d in range(Self.D):
            if not (
                abs(self.low[d]) <= _MAX
                and abs(self.high[d]) <= _MAX
                and self.low[d] <= self.high[d]
            ):
                raise Error("box bounds must be finite and ordered")

    def intersects(self, other: Self) -> Bool:
        """Closed contact counts; borrow two valid boxes, O(1) scratch."""
        for d in range(Self.D):
            if self.high[d] < other.low[d] or other.high[d] < self.low[d]:
                return False
        return True

    def contains(self, other: Self) -> Bool:
        """Inclusive containment of a valid box; O(1) scratch, no mutation."""
        for d in range(Self.D):
            if self.low[d] > other.low[d] or self.high[d] < other.high[d]:
                return False
        return True

    def union(self, other: Self) -> Self:
        """Return owned minimal enclosing box; O(D) result space."""
        var result = self.copy()
        for d in range(Self.D):
            result.low[d] = min(self.low[d], other.low[d])
            result.high[d] = max(self.high[d], other.high[d])
        return result^

    def _content(self) -> Float64:
        # Saturated volume is only a placement heuristic, never a query bound.
        for d in range(Self.D):
            if self.low[d] == self.high[d]:
                return 0
        var result = Float64(1)
        for d in range(Self.D):
            result = min(_MAX, result * min(_MAX, self.high[d] - self.low[d]))
        return result


@fieldwise_init
struct BoxMove[D: Int](Copyable, Movable):
    """A stable ID and replacement box, validated on relocation. O(D) copy."""

    var id: Int
    var box: Box[Self.D]


@fieldwise_init
struct _MoveTarget(ImplicitlyCopyable):
    var id: Int
    var request: Int
    var node: Int
    var slot: Int


@fieldwise_init
struct SpatialRecord[T: Copyable & Deinitable, D: Int](Copyable, Movable):
    """Owned snapshot: stable tree-local ID, box and generic payload."""

    var id: Int
    var box: Box[Self.D]
    var value: Self.T


@fieldwise_init
struct SpatialNeighbors[T: Copyable & Deinitable, D: Int](Copyable, Movable):
    """Owned nearest hits and traversal counts. See docs/blue1/filtered_nearest.md.

    Storage and copy O(1+hits·D) plus payload storage and copy costs.
    """

    var records: List[SpatialRecord[Self.T, Self.D]]
    var visited_nodes: Int
    var examined_entries: Int


@fieldwise_init
struct _Entry[T: Copyable & Deinitable, D: Int](Copyable, Movable):
    var box: Box[Self.D]
    var child: Int
    var record: Optional[SpatialRecord[Self.T, Self.D]]


@fieldwise_init
struct _Node[T: Copyable & Deinitable, D: Int](Copyable, Movable):
    var level: Int
    var parent: Int  # -1 for the root and for free slots.
    var entries: List[_Entry[Self.T, Self.D]]


@fieldwise_init
struct _Orphan[T: Copyable & Deinitable, D: Int](Movable):
    var level: Int
    var entry: _Entry[Self.T, Self.D]


@fieldwise_init
struct _Candidate(Copyable, Movable):
    var distance: _Squared
    var node: Int
    var slot: Int
    var id: Int


def _nearer(a: _Candidate, b: _Candidate) -> Bool:
    var order = a.distance.compare(b.distance)
    return order < 0 or (order == 0 and a.id < b.id)


def _farther(a: _Candidate, b: _Candidate) -> Bool:
    return _nearer(b, a)


def _squared[D: Int](point: Point[D], box: Box[D]) -> _Squared:
    var distance = _Squared()
    for d in range(D):
        var x = point.coords[d]
        if x < box.low[d]:
            distance.add_gap(x, box.low[d])
        elif x > box.high[d]:
            distance.add_gap(x, box.high[d])
    return distance^


struct RTree[T: Copyable & Deinitable, D: Int, capacity: Int = 16](
    Copyable, Movable, Sized
):
    """Owning dynamic box multiset with quadratic splits and level reinsertion.

    D>0, capacity>=4; minimum occupancy is capacity//2. IDs are never reused
    within a tree, even after clear. Copies fork the ID namespace. Results are
    independent copies, sorted for nearest queries; no borrowed views escape.
    A hash map from ID to leaf and parent links locate a record without a scan.
    See docs/r-tree.md for variable-capacity and allocation bounds.
    """

    var _nodes: List[_Node[Self.T, Self.D]]
    var _free: List[Int]
    var _leaf_of: HashMap[Int, Int]
    var _root: Int
    var _size: Int
    var _next_id: Int

    def __init__(out self):
        """Construct empty in O(1); compile-time check dimension/capacity."""
        comptime assert Self.D > 0, "dimension must be positive"
        comptime assert Self.capacity >= 4, "capacity must be at least four"
        self._nodes = List[_Node[Self.T, Self.D]]()
        self._free = List[Int]()
        self._leaf_of = HashMap[Int, Int]()
        self._root = -1
        self._size = 0
        self._next_id = 0

    def __len__(self) -> Int:
        """Live record count in O(1), including duplicates; empty returns 0."""
        return self._size

    def clear(mut self):
        """Release all records and arena storage; preserve next ID, O(A+nD)."""
        self._nodes = List[_Node[Self.T, Self.D]]()
        self._free = List[Int]()
        self._leaf_of = HashMap[Int, Int]()
        self._root = -1
        self._size = 0

    def _allocate(mut self, level: Int) -> Int:
        var node = _Node[Self.T, Self.D](
            level, -1, List[_Entry[Self.T, Self.D]]()
        )
        if len(self._free):
            var index = self._free.pop()
            self._nodes[index] = node^
            return index
        self._nodes.append(node^)
        return len(self._nodes) - 1

    def _release(mut self, index: Int):
        self._nodes[index].entries = List[_Entry[Self.T, Self.D]]()
        self._nodes[index].parent = -1
        self._free.append(index)

    def _adopt(mut self, index: Int, var entry: _Entry[Self.T, Self.D]):
        """Append an entry and point its record ID or child node here.

        Record IDs must already be keys of _leaf_of.
        """
        if self._nodes[index].level == 0:
            self._leaf_of._update_existing(entry.record.value().id, index)
        else:
            self._nodes[entry.child].parent = index
        self._nodes[index].entries.append(entry^)

    def _index_all(mut self) raises:
        """Build the ID map and parent links of a bulk-loaded tree. O(n+1)."""
        self._leaf_of.reserve(self._size)
        for index in range(len(self._nodes)):
            for i in range(len(self._nodes[index].entries)):
                if self._nodes[index].level == 0:
                    var id = self._nodes[index].entries[i].record.value().id
                    _ = self._leaf_of.insert(id, index)
                else:
                    var child = self._nodes[index].entries[i].child
                    self._nodes[child].parent = index

    def _slot_of_child(self, parent: Int, child: Int) -> Int:
        var slot = 0
        while self._nodes[parent].entries[slot].child != child:
            slot += 1
        return slot

    def _slot_of_record(self, leaf: Int, id: Int) -> Int:
        var slot = 0
        while self._nodes[leaf].entries[slot].record.value().id != id:
            slot += 1
        return slot

    def _update_cover(mut self, parent: Int, child: Int) -> Bool:
        """Recompute the box stored for a child. False if it was right."""
        var slot = self._slot_of_child(parent, child)
        var cover = self._bounds(child)
        ref box = self._nodes[parent].entries[slot].box
        if box.contains(cover) and cover.contains(box):
            return False
        box = cover^
        return True

    def _bounds(self, index: Int) -> Box[Self.D]:
        var result = self._nodes[index].entries[0].box.copy()
        for i in range(1, len(self._nodes[index].entries)):
            result = result.union(self._nodes[index].entries[i].box)
        return result^

    def _branch(self, index: Int) -> _Entry[Self.T, Self.D]:
        return _Entry[Self.T, Self.D](self._bounds(index), index, None)

    def _split(mut self, index: Int) -> Int:
        var pending = List[_Entry[Self.T, Self.D]]()
        while len(self._nodes[index].entries):
            pending.append(self._nodes[index].entries.pop())
        var sibling = self._allocate(self._nodes[index].level)
        var a = 0
        var b = 1
        var waste = -_MAX
        for i in range(len(pending)):
            for j in range(i + 1, len(pending)):
                var score = (
                    pending[i].box.union(pending[j].box)._content()
                    - pending[i].box._content()
                ) - pending[j].box._content()
                if score > waste:
                    waste = score
                    a = i
                    b = j
        # a < b; pop the larger index first.
        self._adopt(sibling, pending.pop(b))
        self._adopt(index, pending.pop(a))
        var left = self._bounds(index)
        var right = self._bounds(sibling)
        while len(pending):
            var selected = 0
            var to_left = True
            var nl = len(self._nodes[index].entries)
            var nr = len(self._nodes[sibling].entries)
            if nl + len(pending) == Self.capacity // 2:
                to_left = True
            elif nr + len(pending) == Self.capacity // 2:
                to_left = False
            else:
                var difference = Float64(-1)
                var lc = left._content()
                var rc = right._content()
                for i in range(len(pending)):
                    var dl = left.union(pending[i].box)._content() - lc
                    var dr = right.union(pending[i].box)._content() - rc
                    if abs(dl - dr) > difference:
                        selected = i
                        difference = abs(dl - dr)
                        to_left = dl < dr or (
                            dl == dr and (lc < rc or (lc == rc and nl <= nr))
                        )
            var entry = pending.pop(selected)
            if to_left:
                left = left.union(entry.box)
                self._adopt(index, entry^)
            else:
                right = right.union(entry.box)
                self._adopt(sibling, entry^)
        return sibling

    def _insert_at(
        mut self, index: Int, var entry: _Entry[Self.T, Self.D], level: Int
    ) -> Int:
        if self._nodes[index].level == level:
            self._adopt(index, entry^)
        else:
            var selected = 0
            var best_growth = _MAX
            var best_content = _MAX
            for i in range(len(self._nodes[index].entries)):
                var content = self._nodes[index].entries[i].box._content()
                var growth = (
                    self._nodes[index]
                    .entries[i]
                    .box.union(entry.box)
                    ._content()
                    - content
                )
                if growth < best_growth or (
                    growth == best_growth and content < best_content
                ):
                    selected = i
                    best_growth = growth
                    best_content = content
            var child = self._nodes[index].entries[selected].child
            var split = self._insert_at(child, entry^, level)
            var child_bounds = self._bounds(child)
            self._nodes[index].entries[selected].box = child_bounds^
            if split >= 0:
                self._adopt(index, self._branch(split))
        if len(self._nodes[index].entries) > Self.capacity:
            return self._split(index)
        return -1

    def _insert_entry(mut self, var entry: _Entry[Self.T, Self.D], level: Int):
        if self._root < 0:
            self._root = self._allocate(level)
        if not len(self._nodes[self._root].entries):
            self._nodes[self._root].level = level
        var sibling = self._insert_at(self._root, entry^, level)
        if sibling >= 0:
            var old = self._root
            var new_root = self._allocate(self._nodes[old].level + 1)
            self._adopt(new_root, self._branch(old))
            self._adopt(new_root, self._branch(sibling))
            self._root = new_root

    def insert(mut self, box: Box[Self.D], var value: Self.T) raises -> Int:
        """Own value, copy valid box, return fresh ID; duplicates are retained.

        Raise before mutation for invalid box or exhausted IDs. For fixed D/M,
        O(log(n+1)) tree work plus expected amortized O(1) for the ID map and
        amortized arena growth; individual growth O(A+n).
        """
        box.validate()
        if self._next_id == Int.max:
            raise Error("spatial record IDs exhausted")
        var id = self._next_id
        _ = self._leaf_of.insert(id, -1)
        var record = SpatialRecord[Self.T, Self.D](id, box.copy(), value^)
        self._insert_entry(_Entry[Self.T, Self.D](box.copy(), -1, record^), 0)
        self._next_id += 1
        self._size += 1
        return id

    def remove(mut self, id: Int) -> Bool:
        """Erase exactly one ID; unknown/negative IDs return False unchanged.

        Expected O(1) finds the leaf, or its absence. Condensing follows one
        path upward and reinserts orphan entries at their original levels.
        Fixed D/M expected amortized O(log(n+1)) without underflow and
        O(log²(n+1)) tree work at worst, plus arena allocation.
        """
        var found = self._leaf_of.get(id)
        if not found:
            return False
        var node = found.value()
        _ = self._leaf_of.remove(id)
        self._leaf_of._shrink_if_sparse()
        _ = self._nodes[node].entries.pop(self._slot_of_record(node, id))
        var orphans = List[_Orphan[Self.T, Self.D]]()
        while node != self._root:
            var parent = self._nodes[node].parent
            if len(self._nodes[node].entries) < Self.capacity // 2:
                var level = self._nodes[node].level
                while len(self._nodes[node].entries):
                    orphans.append(
                        _Orphan[Self.T, Self.D](
                            level, self._nodes[node].entries.pop()
                        )
                    )
                var slot = self._slot_of_child(parent, node)
                _ = self._nodes[parent].entries.pop(slot)
                self._release(node)
            elif not self._update_cover(parent, node):
                break  # No ancestor changes either.
            node = parent
        self._size -= 1
        # Collected bottom-up; highest levels must be reinserted first.
        while len(orphans):
            var orphan = orphans.pop()
            var level = orphan.level
            self._insert_entry(orphan.entry.copy(), level)
        while (
            self._nodes[self._root].level > 0
            and len(self._nodes[self._root].entries) == 1
        ):
            var old = self._root
            self._root = self._nodes[old].entries[0].child
            self._nodes[self._root].parent = -1
            self._release(old)
        if self._size == 0:
            self.clear()
        return True

    def _refit(mut self, index: Int):
        if not self._nodes[index].level:
            return
        for i in range(len(self._nodes[index].entries)):
            var child = self._nodes[index].entries[i].child
            self._refit(child)
            var cover = self._bounds(child)
            self._nodes[index].entries[i].box = cover^

    def relocate(mut self, changes: List[BoxMove[Self.D]]) raises:
        """Replace b live boxes in place. See docs/blue1/box_relocation.md.

        Borrow requests. Reject duplicates, invalid geometry, missing IDs
        and unrepresentable buffers before mutation. Preserve IDs and
        payloads. Empty is a no-op. With M=capacity and height h, expected
        O(b(log(b+1) + min(hMD, M+nD/b))) time and O(b+hD) scratch: refit
        the paths above the moved boxes, or all covers if b is near n.
        """
        var b = len(changes)
        if not b:
            return
        if b > len(self) or b > Int.max // size_of[_MoveTarget]():
            raise Error("too many box moves")
        var targets = List[_MoveTarget](capacity=b)
        for i in range(b):
            ref move = changes[i]
            move.box.validate()
            if move.id < 0 or move.id >= self._next_id:
                raise Error("unknown box ID")
            targets.append(_MoveTarget(move.id, i, -1, -1))
        sort[stable=True](targets, lambda a, b: a.id < b.id)
        for i in range(1, b):
            if targets[i].id == targets[i - 1].id:
                raise Error("duplicate box move")
        for i in range(b):
            var id = targets[i].id
            guard case .some(leaf) = self._leaf_of.get(id) else:
                raise Error("removed box ID")
            targets[i].node = leaf
            targets[i].slot = self._slot_of_record(leaf, id)

        # All checks are complete. No arena or payload operations below.
        for t in targets:
            ref box = changes[t.request].box
            ref entry = self._nodes[t.node].entries[t.slot]
            entry.box = box.copy()
            entry.record.value().box = box.copy()
        var height = self._nodes[self._root].level
        if b > len(self) // (Self.capacity * (height + 1)):
            self._refit(self._root)
            return
        for t in targets:
            # Stop below the first cover that is already exact. A later
            # target repairs whatever its own changes require above it.
            var node = t.node
            while node != self._root:
                var parent = self._nodes[node].parent
                if not self._update_cover(parent, node):
                    break
                node = parent

    def query(
        self, box: Box[Self.D]
    ) raises -> List[SpatialRecord[Self.T, Self.D]]:
        """Return copied records intersecting a valid closed box, unsorted.

        Invalid boxes raise even on empty trees. Worst-case O((n+1)D + output-copy
        cost); traversal scratch O(Mh), result O(kD) plus payload storage.
        """
        box.validate()
        var result = List[SpatialRecord[Self.T, Self.D]]()
        var stack = List[Int]()
        if self._root >= 0:
            stack.append(self._root)
        while len(stack):
            var index = stack.pop()
            for entry in self._nodes[index].entries:
                if entry.box.intersects(box):
                    if self._nodes[index].level == 0:
                        result.append(entry.record.value().copy())
                    else:
                        stack.append(entry.child)
        return result^

    def to_list(self) -> List[SpatialRecord[Self.T, Self.D]]:
        """Copy all live records, unsorted; empty gives []. O(A+nD+copies)."""
        var result = List[SpatialRecord[Self.T, Self.D]]()
        for node in self._nodes:
            if node.level == 0:
                for entry in node.entries:
                    result.append(entry.record.value().copy())
        return result^

    def nearest(
        self, point: Point[Self.D]
    ) raises -> SpatialRecord[Self.T, Self.D]:
        """Return the closest owned record, breaking ties by lowest ID.

        Empty tree or nonfinite point raises. Same bounds and borrowing as knn(1).
        """
        var hits = self.knn(point, 1)
        if not len(hits):
            raise Error("nearest requires a nonempty tree")
        return hits.pop()

    def knn(
        self, point: Point[Self.D], k: Int
    ) raises -> List[SpatialRecord[Self.T, Self.D]]:
        """Copy min(k,n) records by exact closed-box distance then ID.

        Empty or k=0 returns []. Negative k or nonfinite point raises.
        No mutation or invalidation. Worst case O((n+1)D+n log(n+1))
        plus payload copies, O(n+1) scratch and O(min(k,n)D) plus payloads
        for output. See docs/r-tree.md for pruning and arithmetic.
        """
        var hits, _ = self._knn(point, k)
        return hits^

    def _knn(
        self, point: Point[Self.D], k: Int
    ) raises -> Tuple[List[SpatialRecord[Self.T, Self.D]], Int]:
        var records, _, count = self._nearest_search(
            point, k, lambda _box: True
        )
        return records^, count

    def knn_intersecting(
        self, point: Point[Self.D], window: Box[Self.D], k: Int
    ) raises -> SpatialNeighbors[Self.T, Self.D]:
        """Copy up to k nearest whole boxes intersecting the closed window.

        Borrow inputs. Break exact distance ties by ID. Empty, k=0 and
        misses return no records. Reject invalid inputs even when empty.
        For E examined entries, O(D+E(D+log(E+1))) time plus copies,
        O(1+E) scratch and output space proportional to returned records.
        """
        window.validate()
        var hits, nodes, count = self._nearest_search(
            point, k, lambda b: b.intersects(window)
        )
        return SpatialNeighbors[Self.T, Self.D](hits^, nodes, count)

    def _nearest_search(
        self,
        point: Point[Self.D],
        k: Int,
        eligible: Some[def(Box[Self.D]) -> Bool],
    ) raises -> Tuple[List[SpatialRecord[Self.T, Self.D]], Int, Int]:
        point.validate()
        if k < 0:
            raise Error("k must be nonnegative")
        var limit = min(k, len(self))
        comptime Record = SpatialRecord[Self.T, Self.D]
        if limit == 0:
            return List[Record](), 0, 0
        # Both heaps contain disjoint subtrees or distinct records.
        if len(self) > Int.max // size_of[_Candidate]() // 2:
            raise Error("nearest search capacity overflow")
        var frontier = PriorityQueue[_Candidate, _nearer]()
        var best = PriorityQueue[_Candidate, _farther]()
        var visited = 0
        var nodes = 0
        frontier.push(_Candidate(_Squared(), self._root, -1, -1))
        while len(frontier):
            var current = frontier.pop()
            # Branch IDs are -1 so equal bounds always stay eligible.
            if len(best) == limit and _nearer(best.peek_ref(), current):
                break
            nodes += 1
            ref node = self._nodes[current.node]
            for i in range(len(node.entries)):
                visited += 1
                ref entry = node.entries[i]
                # Only hereditary rejection predicates are valid here.
                if not eligible(entry.box):
                    continue
                var distance = _squared(point, entry.box)
                if node.level:
                    var branch = _Candidate(distance^, entry.child, -1, -1)
                    if len(best) < limit or _nearer(branch, best.peek_ref()):
                        frontier.push(branch^)
                else:
                    var hit = _Candidate(
                        distance^, current.node, i, entry.record.value().id
                    )
                    if len(best) == limit:
                        if not _nearer(hit, best.peek_ref()):
                            continue
                        _ = best.pop()
                    best.push(hit^)
        if len(best) > Int.max // size_of[Record]():
            raise Error("nearest result capacity overflow")
        var hits = List[Record](capacity=len(best))
        while len(best):
            var item = best.pop()
            hits.append(
                self._nodes[item.node].entries[item.slot].record.value().copy()
            )
        hits.reverse()
        return hits^, nodes, visited
