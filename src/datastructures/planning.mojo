"""Scheduling and costed plans with original coordinates. See docs/planning.md."""

from std.collections import ImmSpan
from std.sys import size_of
from std.collections.binary_heap import BinaryHeap
from .bounds import _bound_index


union PlanningError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid planning input or an unrepresentable optimum."""

    case invalid_interval(Int)
    case cost_overflow()
    case negative_dimension(Int)
    case incompatible_chain(Int)
    # Kept for compatibility. No planner in this module raises it now.
    case table_too_large()
    case invalid_grid()


@fieldwise_init
struct WeightedJob(ImplicitlyCopyable):
    """A signed reward for a job with start <= finish. Instants are allowed."""

    var start: Int
    var finish: Int
    var reward: Int


@fieldwise_init
struct JobSchedule(Copyable, Movable):
    """Owned original job indices in execution order and their total reward.

    Copying takes linear time and space in selected jobs. Moving is constant.
    """

    var reward: Int
    var jobs: List[Int]


def _job_order(jobs: ImmSpan[WeightedJob, _]) raises PlanningError -> List[Int]:
    var order = List[Int](capacity=len(jobs))
    for i in range(len(jobs)):
        if jobs[i].start > jobs[i].finish:
            raise PlanningError.invalid_interval(i)
        order.append(i)

    def before(x: Int, y: Int) {jobs} -> Bool:
        if jobs[x].finish != jobs[y].finish:
            return jobs[x].finish < jobs[y].finish
        return jobs[x].start < jobs[y].start

    sort[stable=True](order, before)
    return order^


def _job_prefix(
    jobs: ImmSpan[WeightedJob, _], order: ImmSpan[Int, _], i: Int
) -> Int:
    return _bound_index(
        order[:i],
        jobs[order[i]].start,
        lambda idx, t {jobs}: jobs[idx].finish <= t,
    )


def weighted_schedule(
    jobs: ImmSpan[WeightedJob, _]
) raises PlanningError -> JobSchedule:
    """Maximize reward with each selected finish <= the next selected start.

    Require start <= finish, checked in original order. Instant jobs may
    chain at either endpoint, never inside another selected job. Allow
    an empty solution of reward zero. Process by (finish,start,index),
    preferring to skip the current job on ties. Reject an optimum above
    Int.max. O(1+n log(n+1)) worst-case time and O(n) scratch and output.
    No input mutation or escaping references. Failure publishes no plan.
    """
    var order = _job_order(jobs)
    var best = List[Int](capacity=len(jobs))
    var link = List[Int](capacity=len(jobs))
    var total = 0
    for i in range(len(order)):
        var p = _job_prefix(jobs, order, i)
        var base = best[p - 1] if p else 0
        var gain = jobs[order[i]].reward
        if gain > Int.max - base:
            raise PlanningError.cost_overflow()
        var take = base + gain
        link.append(p if take > total else -1)
        total = max(total, take)
        best.append(total)
    var selected = List[Int]()
    var count = len(jobs)
    while count:
        count -= 1
        if link[count] >= 0:
            selected.append(order[count])
            count = link[count]
    selected.reverse()
    return JobSchedule(total, selected^)


@fieldwise_init
struct Booking(ImplicitlyCopyable):
    """One half-open occupancy [start,finish). Empty uses no room."""

    var start: Int
    var finish: Int


@fieldwise_init
struct RoomPlan(Copyable, Movable):
    """Minimum room count and one owned room number per original booking.

    Numbers are zero-based, with -1 for no occupancy. Copying needs O(n)
    time and space. Moves take O(1).
    """

    var count: Int
    var rooms: List[Int]


@fieldwise_init
struct _Release(Comparable, ImplicitlyCopyable):
    var finish: Int
    var room: Int

    # BinaryHeap is a max-heap. Reverse lexicographic priority without
    # negating the finish, which may be at an integer extreme.
    def __lt__(self, other: Self) -> Bool:
        if self.finish != other.finish:
            return self.finish > other.finish
        return self.room > other.room

    def __eq__(self, other: Self) -> Bool:
        return self.finish == other.finish and self.room == other.room


def assign_rooms(items: ImmSpan[Booking, _]) raises PlanningError -> RoomPlan:
    """Assign a minimum number of rooms to half-open intervals.

    Check start <= finish in input order. Empty bookings get -1 and an
    empty input needs zero rooms. Process simultaneous starts by input
    position and reuse the earliest release, breaking ties by room number.
    No mutation, partial result on failure or retained borrows. O(1+n
    log(n+1)) worst-case time with O(n) scratch and output.
    """
    var order = List[Int]()
    for i in range(len(items)):
        if items[i].finish < items[i].start:
            raise PlanningError.invalid_interval(i)
        if items[i].finish > items[i].start:
            order.append(i)
    sort[stable=True](
        order, lambda x, y {items}: items[x].start < items[y].start
    )
    var heap = BinaryHeap[_Release]()
    var rooms = List[Int](length=len(items), fill=-1)
    for i in order:
        var room = len(heap)
        if len(heap) and heap.peek().finish <= items[i].start:
            room = heap.pop().room
        heap.push(_Release(items[i].finish, room))
        rooms[i] = room
    return RoomPlan(len(heap), rooms^)


@fieldwise_init
struct MatrixShape(ImplicitlyCopyable):
    """Numbers of rows and columns. Zero is a valid dimension."""

    var rows: Int
    var cols: Int


@fieldwise_init
struct ChainProduct(ImplicitlyCopyable):
    """Multiply adjacent partial products [first,split) and [split,stop)."""

    var first: Int
    var split: Int
    var stop: Int


@fieldwise_init
struct MatrixChainPlan(Copyable, Movable):
    """Minimum scalar multiplication count and owned postorder products.

    Original matrix numbers are zero-based. Copying is linear in products.
    Moving takes O(1).
    """

    var cost: Int
    var products: List[ChainProduct]


def _chain_cost(left: Int, right: Int, a: Int, b: Int, c: Int) -> Int:
    # Negative is an unreachable cost. No overflowing intermediate is formed.
    if left < 0 or right < 0 or left > Int.max - right:
        return -1
    var base = left + right
    if not a or not b or not c:
        return base
    if a > (Int.max - base) // b // c:
        return -1
    return base + a * b * c


def _table_chain(
    shapes: ImmSpan[MatrixShape, _]
) raises PlanningError -> MatrixChainPlan:
    # Interval programming over at least two compatible matrices.
    var n = len(shapes)
    var best = List[Int](length=n * n, fill=-1)
    var cut = List[Int](length=n * n, fill=0)
    for i in range(n):
        best[i * n + i] = 0
    for length in range(2, n + 1):
        for i in range(n - length + 1):
            var j = i + length - 1
            var at = i * n + j
            for k in range(i + 1, j + 1):
                var cost = _chain_cost(
                    best[i * n + k - 1],
                    best[k * n + j],
                    shapes[i].rows,
                    shapes[k].rows,
                    shapes[j].cols,
                )
                if cost >= 0 and (best[at] < 0 or cost < best[at]):
                    best[at] = cost
                    cut[at] = k
    if best[n - 1] < 0:
        raise PlanningError.cost_overflow()
    # Reverse root-right-left order to execute children before each parent.
    var stack = List[Tuple[Int, Int]]()
    var products = List[ChainProduct](capacity=n - 1)
    stack.append((0, n))
    while len(stack):
        var (i, j) = stack.pop()
        var k = cut[i * n + j - 1]
        products.append(ChainProduct(i, k, j))
        if k - i > 1:
            stack.append((i, k))
        if j - k > 1:
            stack.append((k, j))
    products.reverse()
    return MatrixChainPlan(best[n - 1], products^)


comptime _ChainSum = SIMD[DType.int128, 1]
comptime _ChainWide = SIMD[DType.int256, 1]


@fieldwise_init
struct _ChainArc(ImplicitlyCopyable):
    # A diagonal from position first to last whose inner vertices all exceed
    # both ends. Keeping it pays once the smallest vertex outside its region
    # weighs more than cost/weight.
    var first: Int
    var last: Int
    var product: _ChainSum
    var weight: _ChainSum
    var cost: _ChainSum
    # The next kept diagonal inwards at each end.
    var from_first: Int
    var to_last: Int
    # A diagonal joined to a later one lives and dies with it.
    var kept: Bool
    var joined: Int
    # Links of a leftist heap with the largest cost/weight on top.
    var left: Int
    var right: Int
    var rank: Int

    def at_least(self, other: Self) -> Bool:
        return _ChainWide(self.cost) * _ChainWide(other.weight) >= _ChainWide(
            other.cost
        ) * _ChainWide(self.weight)


def _meld(mut arcs: List[_ChainArc], a: Int, b: Int) -> Int:
    # Recursion follows two right spines, of logarithmic length.
    if a < 0 or b < 0:
        return max(a, b)
    var top = a
    var other = b
    if not arcs[a].at_least(arcs[b]):
        top = b
        other = a
    var child = _meld(arcs, arcs[top].right, other)
    var left = arcs[top].left
    if left < 0 or arcs[left].rank < arcs[child].rank:
        arcs[top].left = child
        child = left
    else:
        arcs[top].left = left
    arcs[top].right = child
    arcs[top].rank = 1 + (arcs[child].rank if child >= 0 else 0)
    return top


struct _ChainPolygon:
    # Vertices are the dimensions, rotated to put the first smallest one at
    # position 0 and again at the end. Triangles are products.
    var weights: List[Int]
    var shift: Int
    var sides: List[_ChainSum]
    var arcs: List[_ChainArc]
    # Outermost kept diagonal starting or ending at each position.
    var starting: List[Int]
    var ending: List[Int]

    def __init__(out self, dims: ImmSpan[Int, _]) raises PlanningError:
        var n = len(dims)
        self.shift = 0
        for i in range(n):
            if dims[i] < dims[self.shift]:
                self.shift = i
        self.weights = List[Int](capacity=n + 1)
        self.sides = List[_ChainSum](capacity=n + 1)
        for i in range(n + 1):
            self.weights.append(dims[(self.shift + i) % n])
        self.sides.append(0)
        self.arcs = List[_ChainArc]()
        self.starting = List[Int](length=n + 1, fill=-1)
        self.ending = List[Int](length=n + 1, fill=-1)
        for i in range(n):
            var total = self.sides[i] + self.product(i, i + 1)
            # With four or more sides each triangle has at most two, and
            # costs at least their mean. Thus no optimum is below half the
            # total. This also keeps every later value within 128 bits.
            if total > 2 * _ChainSum(Int.max):
                raise PlanningError.cost_overflow()
            self.sides.append(total)

    def product(self, i: Int, j: Int) -> _ChainSum:
        return _ChainSum(self.weights[i]) * _ChainSum(self.weights[j])

    def inside(self, first: Int, last: Int) -> _ChainSum:
        return self.sides[last] - self.sides[first] - self.product(first, last)

    def pop(mut self, heap: Int) -> Int:
        var arc = self.arcs[heap]
        self.starting[arc.first] = arc.from_first
        self.ending[arc.last] = arc.to_last
        return _meld(self.arcs, arc.left, arc.right)

    def drop(mut self, var heap: Int, limit: Int, mut weight: _ChainSum) -> Int:
        # A fan from a vertex of this weight now costs no more.
        while (
            heap >= 0
            and self.arcs[heap].cost
            >= _ChainSum(limit) * self.arcs[heap].weight
        ):
            weight += self.arcs[heap].weight
            self.arcs[heap].kept = False
            heap = self.pop(heap)
        return heap

    def add(
        mut self, first: Int, last: Int, var heap: Int, inner: _ChainSum
    ) -> Int:
        # The heap holds the kept diagonals below, whose maximal members
        # enclose inner in total.
        var product = self.product(first, last)
        var weight = self.inside(first, last) - inner
        var at_first = self.weights[first] <= self.weights[last]
        var low = self.weights[first if at_first else last]
        heap = self.drop(heap, low, weight)
        # The region is a fan from its smaller end. Its first edge there is
        # a side or a kept diagonal, and is not multiplied.
        var edge: _ChainSum
        if at_first:
            var k = self.starting[first]
            edge = self.product(
                first, self.arcs[k].last if k >= 0 else first + 1
            )
        else:
            var k = self.ending[last]
            edge = self.product(
                self.arcs[k].first if k >= 0 else last - 1, last
            )
        var id = len(self.arcs)
        var arc = _ChainArc(
            first,
            last,
            product,
            weight,
            _ChainSum(low) * (weight + product - edge),
            -1,
            -1,
            True,
            -1,
            -1,
            -1,
            1,
        )
        while heap >= 0 and self.arcs[heap].at_least(arc):
            # The one below pays while this diagonal is kept, and never
            # otherwise.
            arc.weight += self.arcs[heap].weight
            arc.cost += self.arcs[heap].cost
            self.arcs[heap].joined = id
            heap = self.pop(heap)
        # Everything left on the heap ranks below this diagonal.
        arc.left = heap
        arc.from_first = self.starting[first]
        arc.to_last = self.ending[last]
        self.arcs.append(arc)
        self.starting[first] = id
        self.ending[last] = id
        return id

    def partition(mut self):
        # One sweep finds all candidate diagonals, inner ones first.
        var n = len(self.weights) - 1
        var stack: List[Int] = [0]
        # Disjoint finished diagonals from left to right. Each tops a heap of
        # the kept ones in its region.
        var done = List[Int]()
        for last in range(1, n):
            while self.weights[stack[len(stack) - 1]] > self.weights[last]:
                _ = stack.pop()
                var first = stack[len(stack) - 1]
                if not first:
                    continue
                var heap = -1
                var inner = _ChainSum(0)
                while (
                    len(done) and self.arcs[done[len(done) - 1]].first >= first
                ):
                    var child = done.pop()
                    inner += self.inside(
                        self.arcs[child].first, self.arcs[child].last
                    )
                    heap = _meld(self.arcs, heap, child)
                done.append(self.add(first, last, heap, inner))
            stack.append(last)
        var heap = -1
        for child in done:
            heap = _meld(self.arcs, heap, child)
        var ignored = _ChainSum(0)
        _ = self.drop(heap, self.weights[0], ignored)
        for i in range(len(self.arcs) - 1, -1, -1):
            if self.arcs[i].joined >= 0:
                self.arcs[i].kept = self.arcs[self.arcs[i].joined].kept

    def fan(
        self,
        ring: ImmSpan[Int, _],
        mut products: List[ChainProduct],
        mut cost: _ChainSum,
    ):
        # Split a region into triangles at its first smallest vertex.
        var n = len(ring)
        var apex = 0
        for i in range(n):
            if self.weights[ring[i]] < self.weights[ring[apex]]:
                apex = i
        for step in range(1, n - 1):
            var i = ring[(apex + step) % n]
            var j = ring[(apex + step + 1) % n]
            cost += self.product(i, j) * _ChainSum(self.weights[ring[apex]])
            products.append(self.triangle(ring[apex], i, j))

    def triangle(self, a: Int, b: Int, c: Int) -> ChainProduct:
        # Return positions to the original boundaries, then order them.
        var n = len(self.weights) - 1
        var x = (a + self.shift) % n
        var y = (b + self.shift) % n
        var z = (c + self.shift) % n
        var low = min(x, y, z)
        var high = max(x, y, z)
        return ChainProduct(low, (x ^ y ^ z) ^ (low ^ high), high)

    def plan(self) raises PlanningError -> MatrixChainPlan:
        var n = len(self.weights) - 1
        var products = List[ChainProduct](capacity=n - 2)
        var cost = _ChainSum(0)
        # Close each kept region from inside out, then cut it off.
        var following = List[Int](length=n, fill_with=lambda i: i + 1)
        var ring = List[Int]()
        for arc in self.arcs:
            if arc.kept:
                ring.clear()
                var at = arc.first
                while at < arc.last:
                    ring.append(at)
                    at = following[at]
                ring.append(at)
                self.fan(ring, products, cost)
                following[arc.first] = arc.last
        ring.clear()
        var at = 0
        while at < n:
            ring.append(at)
            at = following[at]
        self.fan(ring, products, cost)
        if cost > _ChainSum(Int.max):
            raise PlanningError.cost_overflow()

        # Left subproducts stop earlier. Right ones start later.
        def before(a: ChainProduct, b: ChainProduct) -> Bool:
            return a.stop < b.stop or (a.stop == b.stop and a.first > b.first)

        sort[stable=True](products, before)
        return MatrixChainPlan(Int(cost), products^)


def _polygon_chain(
    dims: ImmSpan[Int, _]
) raises PlanningError -> MatrixChainPlan:
    # Hu and Shing's partition of a polygon with at least four sides, whose
    # vertices are nonnegative dimensions.
    var n = len(dims)
    for apex in range(n):
        if not dims[apex]:
            # Every product through a zero dimension is free. Grow the
            # operands ending there, then those starting there.
            var products = List[ChainProduct](capacity=n - 2)
            for i in range(apex - 2, -1, -1):
                products.append(ChainProduct(i, i + 1, apex))
            for i in range(apex + 2, n):
                products.append(ChainProduct(apex, i - 1, i))
            if 0 < apex < n - 1:
                products.append(ChainProduct(0, apex, n - 1))
            return MatrixChainPlan(0, products^)
    var polygon = _ChainPolygon(dims)
    polygon.partition()
    return polygon.plan()


# Longer chains leave the cubic table. Up to 64 products keep the documented
# choice of splits.
comptime _TableChain = 65


def matrix_chain(
    shapes: ImmSpan[MatrixShape, _]
) raises PlanningError -> MatrixChainPlan:
    """Choose a parenthesization for conventional dense matrix products.

    Check nonnegative dimensions and compatibility in original order.
    Empty and single chains use zero operations. Up to 65 matrices, choose
    the first split of minimum cost for each range. Longer chains get a
    deterministic plan of minimum cost with no promised choice among ties.
    Reject an unrepresentable optimum. No multiplication of data, input
    mutation, partial result on failure or retained reference.
    O(1+n log(n+1)) worst-case time, O(1+n) scratch and output.
    """
    var n = len(shapes)
    for i in range(n):
        if shapes[i].rows < 0 or shapes[i].cols < 0:
            raise PlanningError.negative_dimension(i)
        if i and shapes[i - 1].cols != shapes[i].rows:
            raise PlanningError.incompatible_chain(i)
    if n < 2:
        return MatrixChainPlan(0, List[ChainProduct]())
    if n <= _TableChain:
        return _table_chain(shapes)
    var dims = List[Int](capacity=n + 1)
    dims.append(shapes[0].rows)
    for shape in shapes:
        dims.append(shape.cols)
    return _polygon_chain(dims)


@fieldwise_init
struct GridPath(Copyable, Movable):
    """Minimum signed cost and owned row-major cell indices from start to end.

    Copying takes linear time and space in path length. Moves are constant.
    """

    var cost: Int
    var cells: List[Int]


comptime _GridCost = SIMD[DType.int128, 1]


def minimum_grid_path(
    costs: ImmSpan[Int, _], blocked: ImmSpan[Bool, _], rows: Int, cols: Int
) raises PlanningError -> Optional[GridPath]:
    """Go right or down between opposite corners, paying for both endpoints.

    Require nonnegative dimensions and exactly rows*cols entries in
    each row-major input. Blocked cells cannot be visited. Prefer an
    arrival from above on ties. Return None for either empty axis or
    no route. Reject an optimum outside Int. No mutation, partial
    result or escaping borrow. O(1+rows*cols) time and scratch, and
    O(rows+cols) output for a successful path.
    """
    if rows < 0 or cols < 0 or (rows and cols > Int.max // rows):
        raise PlanningError.invalid_grid()
    if rows * cols != len(costs) or len(blocked) != len(costs):
        raise PlanningError.invalid_grid()
    if not len(costs) or blocked[0] or blocked[len(costs) - 1]:
        return None
    # Zero means unreachable. One and two mean up and left. Three
    # marks the origin. A reachable path visits at most Int.max cells.
    var parent = List[UInt8](length=len(costs), fill=0)
    var best = List[_GridCost](length=cols, fill=0)
    parent[0] = 3
    best[0] = _GridCost(costs[0])
    for i in range(1, len(costs)):
        if blocked[i]:
            continue
        var col = i % cols
        var above = i >= cols and parent[i - cols] != 0
        var left = col > 0 and parent[i - 1] != 0
        if above and (not left or best[col] <= best[col - 1]):
            parent[i] = 1
            best[col] += _GridCost(costs[i])
        elif left:
            parent[i] = 2
            best[col] = best[col - 1] + _GridCost(costs[i])
    var idx = len(costs) - 1
    if not parent[idx]:
        return None
    var total = best[cols - 1]
    if total < _GridCost(Int.min) or total > _GridCost(Int.max):
        raise PlanningError.cost_overflow()
    var cells = List[Int](capacity=rows - 1 + cols)
    while idx:
        cells.append(idx)
        idx -= cols if parent[idx] == 1 else 1
    cells.append(0)
    cells.reverse()
    return Optional[GridPath](GridPath(Int(total), cells^))
