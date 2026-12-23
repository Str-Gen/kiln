"""Bounded processing of ordered records. See docs/batch-processing.md."""

from std.collections import ImmSpan
from std.sys import size_of
from .monoid import Monoid
from .ordered_map import MapEntry
from .ordering import _sift_stream


trait ExternalRuns:
    """A read-only input bank (0) and disjoint workspace banks (1, 2).

    Report stable source counts for a whole pass. Support sequential
    offset reads in interleaved runs. Preserve each completed bank until
    reset. All operations may raise. Callback costs belong to the store.
    """

    comptime Record: Movable & Deinitable

    def run_count(self, bank: Int) raises -> Int:
        """Return the number of runs, including empty runs."""
        ...

    def run_length(self, bank: Int, run: Int) raises -> Int:
        """Return the nonnegative length of a run in [0,run_count)."""
        ...

    def read(mut self, bank: Int, run: Int, offset: Int) raises -> Self.Record:
        """Read an owned record at a valid zero-based offset."""
        ...

    def start_pass(mut self, bank: Int) raises:
        """Discard the contents of the destination bank."""
        ...

    def begin_run(mut self, bank: Int) raises:
        """Append one empty run to the destination."""
        ...

    def write(mut self, bank: Int, item: Self.Record) raises:
        """Append a copy or serialization to the latest destination run."""
        ...


@fieldwise_init
struct ExternalSortReport(ImplicitlyCopyable):
    """Output location, workload, peak live records and reserved bytes.

    Input runs count nonempty runs. Merge passes exclude initial
    sorting. Buffer bytes cover only the two algorithm work buffers.
    """

    var output_bank: Int
    var records: Int
    var input_runs: Int
    var merge_passes: Int
    var peak_buffered_records: Int
    var buffer_bytes: Int


@fieldwise_init
struct _RunHead[T: Movable & Deinitable](Movable):
    var item: Optional[Self.T]
    var run: Int
    var cursor: Int
    var stop: Int


def external_sort_slot_bytes[T: Movable & Deinitable]() -> Int:
    """Return O(1) workspace bytes for a head and its heap index.

    Exclude allocator metadata and any storage owned indirectly by T.
    """
    return size_of[_RunHead[T]]() + size_of[Int]()


def _write_group[
    S: ExternalRuns
](
    mut store: S,
    source: Int,
    destination: Int,
    mut heads: List[_RunHead[S.Record]],
    mut heap: List[Int],
    less: Some[def(S.Record, S.Record) -> Bool],
) raises:
    store.begin_run(destination)
    for i in range(len(heads)):
        heap.append(i)

    def before(a: Int, b: Int) {heads, less} -> Bool:
        ref x = heads[a].item.value()
        ref y = heads[b].item.value()
        if less(x, y):
            return True
        return not less(y, x) and a < b

    for i in range(len(heap) // 2 - 1, -1, -1):
        _sift_stream(heap, i, before)
    while heap:
        var first = heap[0]
        store.write(destination, heads[first].item.value())
        # Release this record before bringing the next one into memory.
        heads[first].item = None
        if heads[first].cursor < heads[first].stop:
            var cursor = heads[first].cursor
            heads[first].item = store.read(source, heads[first].run, cursor)
            heads[first].cursor += 1
        else:
            var last = heap.pop()
            if not heap:
                break
            heap[0] = last
        _sift_stream(heap, 0, before)
    heads.clear()


def external_stable_sort[
    S: ExternalRuns
](
    mut store: S, budget_bytes: Int, less: Some[def(S.Record, S.Record) -> Bool]
) raises -> ExternalSortReport:
    """Stably sort bounded runs on bank 0 into one run on bank 1 or 2.

    Require a strict weak order. B slots must fit each input run and
    at least two heads if multiple runs are nonempty. Check lengths,
    total Int count and nonnegative budget before writing. Produce a
    single empty run on empty input. Source errors can leave a partial
    destination. Never overwrite bank 0 or retain borrows. No record
    copies outside the store. For n records, R runs and p merge passes
    take O(1+R+n(1+p) log(B+1)) work plus callback costs. Use at most
    budget_bytes of buffer payload and O(1) extra stack space.
    """
    if budget_bytes < 0:
        raise Error("negative sort budget")
    var bytes_per_slot = external_sort_slot_bytes[S.Record]()
    var slots = budget_bytes // bytes_per_slot
    var count = store.run_count(0)
    if count < 0:
        raise Error("negative run count")
    var n = 0
    var nonempty = 0
    var longest = 0
    for run in range(count):
        var length = store.run_length(0, run)
        if length < 0:
            raise Error("negative run length")
        if length > slots:
            raise Error("run exceeds sort budget")
        if length > Int.max - n:
            raise Error("record count exceeds Int")
        n += length
        longest = max(longest, length)
        nonempty += Int(length != 0)
    if nonempty > 1 and slots < 2:
        raise Error("sort budget must fit two merge heads")
    var peak = max(longest, min(nonempty, slots))
    var heads = List[_RunHead[S.Record]](capacity=peak)
    var heap = List[Int](capacity=peak)
    var source = 1
    store.start_pass(source)
    if nonempty == 0:
        store.begin_run(source)
    else:
        for run in range(count):
            var length = store.run_length(0, run)
            if length:
                # A stable initial sort is a merge of singleton streams.
                for i in range(length):
                    heads.append(
                        _RunHead[S.Record](store.read(0, run, i), run, 1, 1)
                    )
                _write_group(store, 0, source, heads, heap, less)
    var active = nonempty
    var passes = 0
    while active > 1:
        var destination = 3 - source
        store.start_pass(destination)
        var groups = 0
        var first = 0
        while first < active:
            var end = first + min(slots, active - first)
            for run in range(first, end):
                var stop = store.run_length(source, run)
                heads.append(
                    _RunHead[S.Record](store.read(source, run, 0), run, 1, stop)
                )
            _write_group(store, source, destination, heads, heap, less)
            groups += 1
            first = end
        active = groups
        source = destination
        passes += 1
    return ExternalSortReport(
        source, n, nonempty, passes, peak, peak * bytes_per_slot
    )


def external_stable_sort[
    S: ExternalRuns
](
    mut store: S, budget_bytes: Int
) raises -> ExternalSortReport where conforms_to(S.Record, Comparable):
    """Use the external stable sort contract with ascending record order."""
    return external_stable_sort(store, budget_bytes, lambda x, y: x < y)


def _pull_ordered[
    K: Copyable & Deinitable & Comparable, V: Copyable & Deinitable
](
    current: Optional[MapEntry[K, V]],
    pull: Some[def() raises -> Optional[MapEntry[K, V]]],
    unique: Bool,
) raises -> Optional[MapEntry[K, V]]:
    var incoming = pull()
    if Bool(current) and Bool(incoming):
        ref a = current.value().key
        ref b = incoming.value().key
        if b < a or (unique and not a < b):
            raise Error("source order violation")
    return incoming^


struct MergeJoin[
    K: Copyable & Deinitable & Comparable,
    L: Copyable & Deinitable,
    R: Copyable & Deinitable,
](Movable):
    """Resumable inner join in left-major order. See docs/batch-processing.md.
    """

    var _left: Optional[MapEntry[Self.K, Self.L]]
    var _right: Optional[MapEntry[Self.K, Self.R]]
    var _group: List[MapEntry[Self.K, Self.R]]
    var _index: Int
    var _peak: Int
    var _started: Bool
    var _failed: Bool

    def __init__(out self):
        """Start empty without pulling input. O(1) time and space."""
        self._left = None
        self._right = None
        self._group = List[MapEntry[Self.K, Self.R]]()
        self._index = 0
        self._peak = 0
        self._started = False
        self._failed = False

    def retained_right(self) -> Int:
        """Return the number of replay rows excluding the right head in O(1)."""
        return len(self._group)

    def peak_right(self) -> Int:
        """Return the maximum replay group length so far in O(1)."""
        return self._peak

    def pump(
        mut self,
        left: Some[def() raises -> Optional[MapEntry[Self.K, Self.L]]],
        right: Some[def() raises -> Optional[MapEntry[Self.K, Self.R]]],
        emit: Some[def(Self.K, Self.L, Self.R) -> Bool],
    ) raises -> Bool:
        """Offer (key,left,right) for each pair of equal keys, including ties.

        Each source supplies owned rows in nondecreasing order or permanent
        None. Order and equality must agree. True accepts an offer. False
        pauses immediately, returning False. Resume with the same sources
        to retry this pair. Drop the join to cancel. True means finished,
        including empty input. An unread suffix need not be visited.
        Borrow only during callbacks. An error in a source, ordering or
        buffer size is terminal. Do not roll back earlier offers or pulls.

        For p pulls and q offers use O(1+p+q) amortized work plus callbacks
        and O(1+g) space for the largest matching right group of length g.
        """

        def proceed() -> Bool:
            return True

        return self.pump(left, right, emit, proceed)

    def pump(
        mut self,
        left: Some[def() raises -> Optional[MapEntry[Self.K, Self.L]]],
        right: Some[def() raises -> Optional[MapEntry[Self.K, Self.R]]],
        emit: Some[def(Self.K, Self.L, Self.R) -> Bool],
        proceed: Some[def() -> Bool],
    ) raises -> Bool:
        """Pump with cooperative cancellation, including unmatched prefixes.

        Use the same sources, result, failure and ownership contract as
        pump(left,right,emit). Poll before reading the initial heads and
        before each step of at most one offer and one pull. False pauses
        without that step. A completed join never polls. Callback costs
        are additional to O(1+pulls+offers) work. Space is unchanged.
        """
        if self._failed:
            raise Error("join already failed")
        self._failed = True
        var done = self._pump(left, right, emit, proceed)
        self._failed = False
        return done

    def _pump(
        mut self,
        left: Some[def() raises -> Optional[MapEntry[Self.K, Self.L]]],
        right: Some[def() raises -> Optional[MapEntry[Self.K, Self.R]]],
        emit: Some[def(Self.K, Self.L, Self.R) -> Bool],
        proceed: Some[def() -> Bool],
    ) raises -> Bool:
        if not self._started:
            if not proceed():
                return False
            self._started = True
            self._left = left()
            if self._left:
                self._right = right()
        while self._left:
            if not proceed():
                return False
            ref row = self._left.value()
            if self._index < len(self._group):
                if not emit(row.key, row.value, self._group[self._index].value):
                    return False
                self._index += 1
            elif Bool(self._right) and row.key == self._right.value().key:
                # The first left row discovers its matches on demand.
                var limit = Int.max // max(
                    1, size_of[MapEntry[Self.K, Self.R]]()
                )
                if (
                    len(self._group) == self._group.capacity()
                    and len(self._group) > limit // 2
                ):
                    raise Error("join group exceeds buffer limit")
                if not emit(row.key, row.value, self._right.value().value):
                    return False
                var following = _pull_ordered(self._right, right, False)
                self._group.append(self._right.take())
                self._peak = max(self._peak, len(self._group))
                self._index += 1
                self._right = following^
            elif Bool(self._group) or (
                Bool(self._right) and row.key < self._right.value().key
            ):
                # Later equal left rows replay the entire completed group.
                var following = _pull_ordered(self._left, left, False)
                if not following or row.key != following.value().key:
                    self._group.clear()
                self._index = 0
                self._left = following^
            elif self._right:
                self._right = _pull_ordered(self._right, right, False)
            else:
                break
        self._left = None
        self._right = None
        self._group = List[MapEntry[Self.K, Self.R]]()
        return True


union GroupingError(Equatable, ImplicitlyCopyable, Writable):
    """First out-of-order row in this batch or oversized result."""

    case unsorted(Int)
    case result_too_large()


struct GroupedReduction[K: Copyable & Deinitable & Comparable, M: Monoid](
    Copyable, Movable
):
    """Keep the one unfinished key between batches. Copies are independent."""

    var _pending: Optional[MapEntry[Self.K, Self.M.Value]]

    def __init__(out self):
        """Start empty. O(1) time and space."""
        self._pending = None

    def feed(
        mut self, rows: ImmSpan[MapEntry[Self.K, Self.M.Value], _]
    ) raises GroupingError -> List[MapEntry[Self.K, Self.M.Value]]:
        """Emit completed groups in order and retain the final group.

        Require nondecreasing keys across batches and representable
        ordered monoid combinations. Equality must agree with ordering.
        Borrow n rows without mutation or escaping references. Own all
        results. Reject descending keys or size overflow without changing
        the carry. Empty input emits nothing. Take O(1+n) time for fixed
        cost copies and combines, O(1) scratch beyond g output records.
        """
        comptime Entry = MapEntry[Self.K, Self.M.Value]
        var groups = 0
        if len(rows) > 0 and Bool(self._pending):
            if rows[0].key < self._pending.value().key:
                raise GroupingError.unsorted(0)
            groups += Int(rows[0].key != self._pending.value().key)
        for i in range(1, len(rows)):
            if rows[i].key < rows[i - 1].key:
                raise GroupingError.unsorted(i)
            groups += Int(rows[i].key != rows[i - 1].key)
        if groups > Int.max // max(1, size_of[Entry]()):
            raise GroupingError.result_too_large()
        var results = List[Entry](capacity=groups)
        for row in rows:
            if Bool(self._pending) and self._pending.value().key == row.key:
                self._pending.value().value = Self.M.combine(
                    self._pending.value().value, row.value
                )
            else:
                if self._pending:
                    results.append(self._pending.take())
                self._pending = row.copy()
        return results^

    def finish(mut self) -> Optional[MapEntry[Self.K, Self.M.Value]]:
        """Move out the last group or return None. Reset in O(1) work."""
        if self._pending:
            return self._pending.take()
        return None


enum ChangeKind(Equatable, ImplicitlyCopyable, Writable):
    """What to do at a single changed key."""

    case insert
    case remove
    case update


@fieldwise_init
struct RecordChange[K: Copyable & Deinitable, V: Copyable & Deinitable](
    Copyable, Movable
):
    """One owned change. Require at least one present value, both for updates.
    """

    var key: Self.K
    var before: Optional[Self.V]
    var after: Optional[Self.V]

    def kind(self) -> ChangeKind:
        """Classify in O(1). Require at least one of before and after."""
        if not self.before:
            return ChangeKind.insert
        if not self.after:
            return ChangeKind.remove
        return ChangeKind.update


struct RecordDiffer[
    K: Copyable & Deinitable & Comparable, V: Copyable & Deinitable & Equatable
](Movable):
    """Incrementally compare unique-key snapshots with two owned heads."""

    var _old: Optional[MapEntry[Self.K, Self.V]]
    var _new: Optional[MapEntry[Self.K, Self.V]]
    var _started: Bool
    var _failed: Bool

    def __init__(out self):
        """Start without reading either source. O(1) time and space."""
        self._old = None
        self._new = None
        self._started = False
        self._failed = False

    def done(self) -> Bool:
        """Return True only after successful exhaustion of both inputs. O(1)."""
        return (
            self._started
            and not self._failed
            and not self._old
            and not self._new
        )

    def read(
        mut self,
        old: Some[def() raises -> Optional[MapEntry[Self.K, Self.V]]],
        new: Some[def() raises -> Optional[MapEntry[Self.K, Self.V]]],
        key_limit: Int,
    ) raises -> List[RecordChange[Self.K, Self.V]]:
        """Visit at most key_limit union keys and return owned changes in order.

        Supply the same two independent sources of strictly increasing
        keys on every call. None means permanent exhaustion. Key equality
        must agree with the order. Equal values emit nothing. Reject a
        negative limit without mutation even after exhaustion. Otherwise
        a zero limit or a completed differ returns an empty list.
        A source, ordering or output size error is terminal and discards
        the current result. Source effects persist. No escaping borrows.
        For k visited keys and e events take O(1+k) work plus callbacks
        and value costs, O(1) scratch and O(e) output space.
        """
        if self._failed:
            raise Error("differ already failed")
        if key_limit < 0:
            raise Error("negative key limit")
        if key_limit == 0 or self.done():
            return List[RecordChange[Self.K, Self.V]]()
        self._failed = True
        var output = self._read(old, new, key_limit)
        self._failed = False
        return output^

    def _read(
        mut self,
        old: Some[def() raises -> Optional[MapEntry[Self.K, Self.V]]],
        new: Some[def() raises -> Optional[MapEntry[Self.K, Self.V]]],
        key_limit: Int,
    ) raises -> List[RecordChange[Self.K, Self.V]]:
        comptime Event = RecordChange[Self.K, Self.V]
        if not self._started:
            self._started = True
            self._old = old()
            self._new = new()
        var output = List[Event]()
        var limit = Int.max // max(1, size_of[Event]())
        for _ in range(key_limit):
            if not self._old and not self._new:
                break
            var take_old = Bool(self._old)
            var take_new = Bool(self._new)
            if take_old and take_new:
                ref a = self._old.value().key
                ref b = self._new.value().key
                take_old = not (b < a)
                take_new = not (a < b)
            if (
                not (take_old and take_new)
                or self._old.value().value != self._new.value().value
            ):
                if (
                    len(output) == output.capacity()
                    and len(output) > limit // 2
                ):
                    raise Error("change batch exceeds buffer limit")
                if not take_new:
                    ref prior = self._old.value()
                    output.append(
                        Event(prior.key.copy(), prior.value.copy(), None)
                    )
                elif not take_old:
                    ref next = self._new.value()
                    output.append(
                        Event(next.key.copy(), None, next.value.copy())
                    )
                else:
                    ref prior = self._old.value()
                    output.append(
                        Event(
                            prior.key.copy(),
                            prior.value.copy(),
                            self._new.value().value.copy(),
                        )
                    )
            if take_old:
                self._old = _pull_ordered(self._old, old, True)
            if take_new:
                self._new = _pull_ordered(self._new, new, True)
        return output^
