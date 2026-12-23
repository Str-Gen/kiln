"""Bounded processing of ordered records. See docs/batch-processing.md."""

from std.sys import size_of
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
