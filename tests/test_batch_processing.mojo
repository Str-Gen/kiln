"""Independent stable sorts, relational models and snapshot replay."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.memory import ArcPointer
from datastructures import (
    MergeJoin,
    MapEntry,
    ExternalRuns,
    external_sort_slot_bytes,
    external_stable_sort,
)


@fieldwise_init
struct _Tag(Movable):
    var serial: Int
    var payload: String
    var counts: ArcPointer[List[Int]]

    def __deinit__(deinit self):
        self.counts[][0] -= 1
        self.counts[][2] += 1


struct _Tape(ExternalRuns, Movable):
    """Instrumentation lives in the store, outside the two algorithm buffers."""

    comptime Record = _Tag
    var banks: List[List[List[Int]]]
    var history: List[List[List[Int]]]
    var reads: Int
    var writes: Int
    var peak: Int
    var fail_at: Int
    var invalid: Int
    var counts: ArcPointer[List[Int]]

    def __init__(out self, var source: List[List[Int]]):
        self.banks = List[List[List[Int]]]()
        self.banks.append(source^)
        self.banks.append(List[List[Int]]())
        self.banks.append(List[List[Int]]())
        self.history = List[List[List[Int]]]()
        self.reads = 0
        self.writes = 0
        self.peak = 0
        self.fail_at = -1
        self.invalid = 0
        # Live tags, high water mark, drops and key comparisons.
        self.counts = ArcPointer[List[Int]](List[Int](length=4, fill=0))

    def run_count(self, bank: Int) raises -> Int:
        if self.invalid == 1:
            return -1
        if self.invalid == 3:
            return external_sort_slot_bytes[_Tag]() + 1
        return len(self.banks[bank])

    def run_length(self, bank: Int, run: Int) raises -> Int:
        if self.invalid == 2 and run == 1:
            return -1
        if self.invalid == 3:
            return Int.max // external_sort_slot_bytes[_Tag]()
        return len(self.banks[bank][run])

    def read(mut self, bank: Int, run: Int, offset: Int) raises -> _Tag:
        if self.invalid == 4 and bank == 1 and offset == 1:
            raise Error("short read")
        self.reads += 1
        self.peak = max(self.peak, self.reads - self.writes)
        self.counts[][0] += 1
        self.counts[][1] = max(self.counts[][1], self.counts[][0])
        var serial = self.banks[bank][run][offset]
        return _Tag(serial, String("tag-", serial), self.counts.copy())

    def start_pass(mut self, bank: Int) raises:
        assert_equal(bank, 1 + len(self.history) % 2)
        assert_equal(self.reads, self.writes)
        self.history.append(List[List[Int]]())
        self.banks[bank].clear()

    def begin_run(mut self, bank: Int) raises:
        self.banks[bank].append(List[Int]())
        self.history[len(self.history) - 1].append(List[Int]())

    def write(mut self, bank: Int, item: _Tag) raises:
        assert_equal(item.payload, String("tag-", item.serial))
        if self.writes == self.fail_at:
            raise Error("short write")
        var last = len(self.banks[bank]) - 1
        self.banks[bank][last].append(item.serial)
        self.history[len(self.history) - 1][last].append(item.serial)
        self.writes += 1


def _by_key(a: _Tag, b: _Tag) -> Bool:
    a.counts[][3] += 1
    return a.serial % 5 > b.serial % 5


def _expected(a: Int, b: Int) -> Bool:
    return a % 5 > b % 5


def _check_sort(source: List[List[Int]], slots: Int) raises:
    var all_tags = List[Int]()
    var longest = 0
    var current = List[List[Int]]()
    for run in source:
        if run:
            all_tags.extend(Span(run))
            longest = max(longest, len(run))
            current.append(run.copy())
            sort[stable=True](current[len(current) - 1], _expected)
    var active = len(current)
    if active == 0:
        current.append(List[Int]())
    var store = _Tape(source.copy())
    var slot = external_sort_slot_bytes[_Tag]()
    var report = external_stable_sort(store, slots * slot, _by_key)
    assert_equal(report.records, len(all_tags))
    assert_equal(report.input_runs, active)
    assert_equal(report.peak_buffered_records, store.peak)
    assert_equal(store.peak, max(longest, min(active, slots)))
    assert_equal(report.buffer_bytes, store.peak * slot)
    assert_true(store.peak <= slots)
    var passes = 0
    while True:
        assert_equal(store.history[passes], current)
        if len(current) == 1:
            break
        var next = List[List[Int]]()
        for first in range(0, len(current), slots):
            var combined = List[Int]()
            for i in range(first, min(first + slots, len(current))):
                combined.extend(Span(current[i]))
            sort[stable=True](combined, _expected)
            next.append(combined^)
        passes += 1
        current = next^
    assert_equal(len(store.history), passes + 1)
    assert_equal(report.merge_passes, passes)
    assert_equal(report.output_bank, 1 + passes % 2)
    assert_equal(store.reads, (passes + 1) * len(all_tags))
    assert_equal(store.writes, store.reads)
    assert_equal(store.counts[][0], 0)
    assert_equal(store.counts[][1], store.peak)
    assert_equal(store.counts[][2], store.reads)
    # At most floor(m/2) heapify calls and m output sifts for a
    # group containing m records. Two comparisons of heads per
    # level and at most two key comparisons per comparison of heads.
    var levels = 0
    var remaining = store.peak
    while remaining > 1:
        remaining //= 2
        levels += 1
    assert_true(store.counts[][3] <= 6 * store.reads * levels)
    assert_equal(store.banks[0], source)
    sort[stable=True](all_tags, _expected)
    assert_equal(store.banks[report.output_bank][0], all_tags)


def test_sort_every_pass_and_peak_records() raises:
    _check_sort([], 0)
    _check_sort([[], [], []], 0)
    _check_sort([[42]], 1)
    _check_sort([[], [42, 2, 37], [], []], 6)
    _check_sort([[55, 10], [5, 30], [25], [0, 40], [95]], 2)
    for slots in [2, 3, 4, 7, 17]:
        for count in [1, 2, 3, 9, 65, 257]:
            var source = List[List[Int]]()
            var tag = 0
            for i in range(count):
                var run = List[Int]()
                for _ in range((i * 11 + count * 7) % (1 + slots)):
                    run.append(tag)
                    tag += 1
                source.append(run^)
            _check_sort(source, slots)


def test_sort_preflight_and_interrupted_merge() raises:
    var store = _Tape([[2, 1], [4, 3], [6, 5]])
    var slot = external_sort_slot_bytes[_Tag]()
    for size in [-1, 0, 2 * slot - 1]:
        with assert_raises(contains="budget"):
            _ = external_stable_sort(store, size, _by_key)
    for invalid in [1, 2]:
        store.invalid = invalid
        with assert_raises(contains="negative"):
            _ = external_stable_sort(store, 2 * slot, _by_key)
    store.invalid = 3
    with assert_raises(contains="record count"):
        _ = external_stable_sort(store, Int.max, _by_key)
    assert_equal(store.reads, 0)
    assert_equal(len(store.history), 0)
    var two = _Tape([[1], [0]])
    with assert_raises(contains="budget"):
        _ = external_stable_sort(two, 2 * slot - 1, _by_key)
    assert_equal(len(two.history), 0)
    store.invalid = 0
    store.fail_at = 8
    var original = store.banks[0].copy()
    with assert_raises(contains="short write"):
        _ = external_stable_sort(store, 2 * slot, _by_key)
    assert_equal(store.banks[0], original)
    assert_equal(store.writes, 8)
    assert_equal(store.banks[1], store.history[0])
    assert_equal(len(store.banks[2][0]), 2)
    assert_equal(store.counts[][0], 0)
    assert_equal(store.counts[][2], store.reads)
    var partial = _Tape(original.copy())
    partial.invalid = 4
    with assert_raises(contains="short read"):
        _ = external_stable_sort(partial, 2 * slot, _by_key)
    assert_equal(partial.banks[0], original)
    assert_equal(partial.counts[][0], 0)
    assert_equal(partial.counts[][1], 2)
    assert_equal(partial.counts[][2], partial.reads)
    _check_sort(original, 2)
    var tiny = _Tape([[], [49], [], [9, 15], [], [], [2]])
    var short_report = external_stable_sort(tiny, Int.max, _by_key)
    assert_equal(short_report.merge_passes, 1)
    assert_equal(short_report.peak_buffered_records, 3)
    assert_equal(short_report.buffer_bytes, 3 * slot)
    var ordered: List[Int] = [49, 9, 2, 15]
    assert_equal(tiny.banks[short_report.output_bank][0], ordered)


comptime _Row = MapEntry[Int, Int]


def _keys(code: Int) -> List[Int]:
    var keys = List[Int]()
    var n = code
    for k in range(3):
        var copies = n % 3
        n //= 3
        for _ in range(copies):
            keys.append(k)
    return keys^


def _join_and_pause(left: List[Int], right: List[Int], pause: Int) raises:
    var wanted = List[Int]()
    var largest = 0
    for i in range(len(left)):
        var matches = 0
        for j in range(len(right)):
            if left[i] == right[j]:
                wanted.append(10000 * left[i] + 100 * i + j)
                matches += 1
        largest = max(largest, matches)
    var a = 0
    var b = 0
    var reads = 0
    var reads_b = 0

    def first() raises {mut a, left, mut reads} -> Optional[_Row]:
        reads += 1
        if a == len(left):
            return None
        a += 1
        return _Row(left[a - 1], a - 1)

    def second() raises {mut b, right, mut reads_b} -> Optional[_Row]:
        reads_b += 1
        if b == len(right):
            return None
        b += 1
        return _Row(right[b - 1], b - 1)

    var results = List[Int]()
    var limit = pause
    var offered = 0

    def send(
        key: Int, x: Int, y: Int
    ) {mut results, limit, mut offered} -> Bool:
        offered = 10000 * key + 100 * x + y
        if len(results) == limit:
            return False
        results.append(offered)
        return True

    var join = MergeJoin[Int, Int, Int]()
    var done = join.pump(first, second, send)
    assert_equal(done, pause >= len(wanted))
    if not done:
        assert_equal(len(results), pause)
        assert_equal(offered, wanted[pause])
        var before = reads + reads_b
        assert_true(not join.pump(first, second, send))
        assert_equal(reads + reads_b, before)
        assert_equal(offered, wanted[pause])
        assert_true(join.retained_right() <= largest)
        limit = Int.max
        assert_true(join.pump(first, second, send))
    var final_reads = reads + reads_b
    assert_true(join.pump(first, second, send))
    assert_equal(reads + reads_b, final_reads)
    assert_true(reads + reads_b <= len(left) + len(right) + 2)
    assert_equal(join.retained_right(), 0)
    assert_equal(join.peak_right(), largest)
    assert_equal(results, wanted)


def test_join_every_pause_and_duplicate_group() raises:
    for x in range(27):
        var left = _keys(x)
        for y in range(27):
            var right = _keys(y)
            var size = 0
            for key in left:
                for other in right:
                    size += Int(key == other)
            for pause in range(size + 1):
                _join_and_pause(left, right, pause)
    _join_and_pause([1, 1, 1], List[Int](length=70, fill=1), 147)
    _join_and_pause([1, 1, 1], List[Int](length=70, fill=1), 12)


def test_join_early_cancel_and_source_errors() raises:
    var pulls = 0

    var offline = False

    def many() raises {mut pulls, offline} -> Optional[_Row]:
        if offline:
            raise Error("unavailable")
        pulls += 1
        return _Row(7, pulls)

    def other() raises -> Optional[_Row]:
        return _Row(7, 7)

    def stop(k: Int, x: Int, y: Int) -> Bool:
        return False

    var join = MergeJoin[Int, Int, Int]()
    assert_true(not join.pump(other, many, stop))
    assert_equal(pulls, 1)
    assert_equal(join.retained_right(), 0)

    def accept(k: Int, x: Int, y: Int) -> Bool:
        return True

    offline = True
    with assert_raises(contains="unavailable"):
        _ = join.pump(other, many, accept)
    with assert_raises(contains="failed"):
        _ = join.pump(other, many, accept)
    var count = 0

    def descending() raises {mut count} -> Optional[_Row]:
        count += 1
        return _Row(8 - count, count)

    var bad = MergeJoin[Int, Int, Int]()
    with assert_raises(contains="order"):
        _ = bad.pump(other, descending, accept)

    def higher() raises -> Optional[_Row]:
        return _Row(9, 0)

    var backwards = MergeJoin[Int, Int, Int]()
    count = 0
    with assert_raises(contains="order"):
        _ = backwards.pump(descending, higher, accept)


def test_join_polling_across_disjoint_prefixes() raises:
    var left_reads = 0
    var right_reads = 0
    var a = 0
    var b = 0
    var offers = 0
    var credits = 0

    def first() raises {mut left_reads, mut a} -> Optional[_Row]:
        left_reads += 1
        if a == 201:
            return None
        a += 1
        return _Row(2 * (a - 1), a)

    def second() raises {mut right_reads, mut b} -> Optional[_Row]:
        right_reads += 1
        if b == 201:
            return None
        b += 1
        return _Row(min(400, 2 * b - 1), b)

    def poll() {mut credits} -> Bool:
        if credits == 0:
            return False
        credits -= 1
        return True

    var shared = -1

    def send(k: Int, x: Int, y: Int) {mut offers, mut shared} -> Bool:
        offers += 1
        shared = k
        return True

    var join = MergeJoin[Int, Int, Int]()
    assert_true(not join.pump(first, second, send, poll))
    assert_equal(left_reads + right_reads, 0)
    # The first credit reads the two heads. Every later credit
    # can advance at most one source or replay one accepted pair.
    for i in range(401):
        credits = 1
        assert_true(not join.pump(first, second, send, poll))
        assert_equal(left_reads + right_reads, i + 2)
        assert_equal(offers, 0)
        assert_equal(join.retained_right(), 0)
    credits = 1
    assert_true(not join.pump(first, second, send, poll))
    assert_equal(offers, 1)
    assert_equal(shared, 400)
    assert_equal(join.retained_right(), 1)
    assert_true(join.pump(first, second, send))
    assert_equal(offers, 1)
    assert_equal(left_reads + right_reads, 404)
    assert_equal(join.retained_right(), 0)
    assert_true(join.pump(first, second, send, poll))
    assert_equal(left_reads + right_reads, 404)


@fieldwise_init
struct _JoinLabel(Copyable, Movable):
    var name: String
    var copies: ArcPointer[Int]
    var drops: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.name = copy.name.copy()
        self.copies = copy.copies.copy()
        self.drops = copy.drops.copy()
        self.copies[] += 1

    def __deinit__(deinit self):
        self.drops[] += 1


def _release_join(
    limit: Int, copies: ArcPointer[Int], drops: ArcPointer[Int]
) raises -> Int:
    comptime L = MapEntry[String, Int]
    comptime R = MapEntry[String, _JoinLabel]
    var a = 0
    var b = 0

    def first() raises {mut a} -> Optional[L]:
        if a == 2:
            return None
        a += 1
        return L("key", a)

    def second() raises {mut b, limit, copies, drops} -> Optional[R]:
        if b == 11 and limit < 0:
            raise Error("interrupted")
        if b == 41:
            return None
        var item = _JoinLabel(String("owned-", b), copies.copy(), drops.copy())
        b += 1
        return R("key" if b <= 40 else "later", item^)

    var offers = List[String]()

    def send(
        k: String, left: Int, right: _JoinLabel
    ) {mut offers, limit} -> Bool:
        if len(offers) == limit:
            return False
        offers.append(String(k, left, " ", right.name))
        return True

    var join = MergeJoin[String, Int, _JoinLabel]()
    if limit < 0:
        with assert_raises(contains="interrupted"):
            _ = join.pump(first, second, send)
        assert_equal(len(offers), 11)
        assert_equal(b, 11)
        with assert_raises(contains="failed"):
            _ = join.pump(first, second, send)
    else:
        var complete = join.pump(first, second, send)
        assert_equal(complete, limit == 80)
        assert_equal(join.retained_right(), 0 if complete else min(limit, 40))
        assert_equal(b, min(limit + 1, 41))
        assert_equal(len(offers), limit)
    for i in range(len(offers)):
        assert_equal(offers[i], String("key", 1 + i // 40, " owned-", i % 40))
    return b


def test_join_moves_and_releases_owned_replay_rows() raises:
    for limit in [-1, 0, 17, 40, 67, 80]:
        var copies = ArcPointer[Int](0)
        var drops = ArcPointer[Int](0)
        var read = _release_join(limit, copies, drops)
        assert_equal(copies[], 0)
        assert_equal(drops[], read)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
