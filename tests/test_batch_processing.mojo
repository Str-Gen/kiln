"""Independent stable sorts, relational models and snapshot replay."""

from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from std.memory import ArcPointer
from datastructures import (
    RecordDiffer,
    ChangeKind,
    GroupedReduction,
    GroupingError,
    Monoid,
    IntSum,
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


comptime _SumRow = MapEntry[Int, Int]


def _aggregate_every_cut(keys: List[Int]) raises:
    var rows = List[_SumRow]()
    var sums = Dict[Int, Int]()
    var ends = List[Int]()
    for i in range(len(keys)):
        var v = (i * 17 + 2) % 13 - 6
        var k = keys[i]
        rows.append(_SumRow(k, v))
        sums[k] = sums.get(k, 0) + v
        if i + 1 == len(keys) or k != keys[i + 1]:
            ends.append(i)
    for mask in range(1 << max(0, len(keys) - 1)):
        var state = GroupedReduction[Int, IntSum]()
        var start = 0
        var groups = 0
        for stop in range(1, len(rows) + 1):
            if stop < len(rows) and ((mask >> (stop - 1)) & 1) == 0:
                continue
            assert_equal(len(state.feed(rows[start:start])), 0)
            var found = state.feed(rows[start:stop])
            var index = 0
            while groups < len(ends) and ends[groups] + 1 < stop:
                var k = keys[ends[groups]]
                assert_true(index < len(found))
                assert_equal(found[index].key, k)
                assert_equal(found[index].value, sums[k])
                groups += 1
                index += 1
            assert_equal(len(found), index)
            start = stop
        assert_equal(len(state.feed(rows[:0])), 0)
        var tail = state.finish()
        assert_equal(Bool(tail), Bool(rows))
        if tail:
            var k = keys[len(keys) - 1]
            assert_equal(tail.value().key, k)
            assert_equal(tail.value().value, sums[k])
            groups += 1
        assert_equal(groups, len(sums))
        assert_true(not state.finish())


def test_reductions_all_chunk_boundaries() raises:
    _aggregate_every_cut([])
    _aggregate_every_cut([-1])
    _aggregate_every_cut(List[Int](length=10, fill=1))
    _aggregate_every_cut([Int.min, -9, -8, -7, 0, 1, 7, 9, 10, Int.max])
    _aggregate_every_cut([-2, -2, -2, 0, 1, 1, 1, 3, 8, 8])


struct _Concat(Monoid):
    comptime Value = String

    @staticmethod
    def identity() -> String:
        return String()

    @staticmethod
    def combine(a: String, b: String) -> String:
        return a + b


def test_reductions_owned_carry_rollback_and_order() raises:
    comptime Entry = MapEntry[String, String]
    var rows: List[Entry] = [
        Entry("b", "first"),
        Entry("b", " second"),
        Entry("c", "third"),
        Entry("a", "last"),
    ]
    var state = GroupedReduction[String, _Concat]()
    assert_equal(len(state.feed(rows[:1])), 0)
    var snapshot = state.copy()
    rows[0].value = "changed"
    rows[0].key = "z"
    with assert_raises(error=GroupingError.unsorted(2)):
        _ = state.feed(rows[1:])
    with assert_raises(error=GroupingError.unsorted(0)):
        _ = state.feed(rows[3:])
    var complete = state.feed(rows[1:3])
    assert_equal(len(complete), 1)
    assert_equal(complete[0].key, "b")
    assert_equal(complete[0].value, "first second")
    assert_equal(snapshot.finish().value().value, "first")
    rows[2].value = "mutated"
    assert_equal(state.finish().value().value, "third")
    assert_equal(len(state.feed(rows[3:])), 0)
    assert_equal(state.finish().value().key, "a")


@fieldwise_init
struct _Affine(ImplicitlyCopyable):
    var scale: Int
    var offset: Int


struct _Compose(Monoid):
    comptime Value = _Affine

    @staticmethod
    def identity() -> _Affine:
        return _Affine(1, 0)

    @staticmethod
    def combine(a: _Affine, b: _Affine) -> _Affine:
        # Apply the first transformation before the second.
        return _Affine(
            b.scale * a.scale % 17, (b.scale * a.offset + b.offset) % 17
        )


def test_grouped_composition_matches_direct_action() raises:
    comptime Entry = MapEntry[Int, _Affine]
    var rows = List[Entry]()
    for group in range(43):
        for j in range(1 + (group * 11) % 23):
            rows.append(
                Entry(group, _Affine((j + 3) % 17, (group * 7 + j) % 17))
            )
    for size in [1, 2, 7, 31, 1024]:
        var state = GroupedReduction[Int, _Compose]()
        var result = List[Entry]()
        for start in range(0, len(rows), size):
            var batch = state.feed(rows[start : min(start + size, len(rows))])
            result.extend(batch^)
        var tail = state.finish()
        result.append(tail.take())
        assert_equal(len(result), 43)
        for x in range(17):
            var i = 0
            for group in range(43):
                var y = x
                while i < len(rows) and rows[i].key == group:
                    ref f = rows[i].value
                    y = (y * f.scale + f.offset) % 17
                    i += 1
                assert_equal(result[group].key, group)
                ref total = result[group].value
                assert_equal((x * total.scale + total.offset) % 17, y)
            assert_equal(i, len(rows))


comptime _Item = MapEntry[Int, Int]


def _snapshot(code: Int) -> List[_Item]:
    var n = code
    var rows = List[_Item]()
    for k in range(4):
        if n % 3:
            rows.append(_Item(3 * k - 4, n % 3 - 1))
        n //= 3
    return rows^


def _replay(old: List[_Item], new: List[_Item], size: Int) raises:
    var actual = Dict[Int, Int]()
    var expected = Dict[Int, Int]()
    var keys = List[Int]()
    for e in old:
        actual[e.key] = e.value
        keys.append(e.key)
    for e in new:
        expected[e.key] = e.value
        if e.key not in actual:
            keys.append(e.key)
    sort(keys)
    var i = 0
    var j = 0
    var pulls = 0
    var right_pulls = 0

    def before() raises {old, mut i, mut pulls} -> Optional[_Item]:
        pulls += 1
        if i == len(old):
            return None
        i += 1
        return old[i - 1].copy()

    def after() raises {new, mut j, mut right_pulls} -> Optional[_Item]:
        right_pulls += 1
        if j == len(new):
            return None
        j += 1
        return new[j - 1].copy()

    var diff = RecordDiffer[Int, Int]()
    assert_equal(len(diff.read(before, after, 0)), 0)
    assert_equal(pulls + right_pulls, 0)
    var offset = 0
    while True:
        var events = diff.read(before, after, size)
        var at = 0
        var stop = min(len(keys), offset + size)
        for k in range(offset, stop):
            var key = keys[k]
            if (
                key in actual
                and key in expected
                and actual[key] == expected[key]
            ):
                continue
            assert_true(at < len(events))
            ref event = events[at]
            assert_equal(event.key, key)
            assert_equal(Bool(event.before), key in actual)
            assert_equal(Bool(event.after), key in expected)
            if event.before:
                assert_equal(actual[key], event.before.value())
            if event.after:
                assert_equal(expected[key], event.after.value())
                assert_equal(
                    event.kind(),
                    ChangeKind.update if key in actual else ChangeKind.insert,
                )
                actual[key] = event.after.value()
            else:
                assert_equal(event.kind(), ChangeKind.remove)
                _ = actual.pop(key)
            at += 1
        assert_equal(at, len(events))
        assert_true(i <= stop + 1 and j <= stop + 1)
        offset = stop
        assert_equal(diff.done(), stop == len(keys))
        var previous = pulls + right_pulls
        assert_equal(len(diff.read(before, after, 0)), 0)
        assert_equal(pulls + right_pulls, previous)
        if diff.done():
            break
    assert_equal(len(diff.read(before, after, size)), 0)
    assert_equal(pulls + right_pulls, len(old) + len(new) + 2)
    assert_equal(len(actual), len(expected))
    for k in expected:
        assert_equal(actual[k], expected[k])


def test_record_differ_all_snapshots() raises:
    for old in range(81):
        var source = _snapshot(old)
        for new in range(81):
            var target = _snapshot(new)
            for size in [1, 2, 5]:
                _replay(source, target, size)


def test_differ_invalid_across_calls_and_source_failure() raises:
    comptime Entry = MapEntry[Int, String]
    var cursor = 0
    var last = 2

    def next_row() raises {mut cursor, last} -> Optional[Entry]:
        cursor += 1
        if cursor == 3:
            return Entry(last, "invalid")
        return Entry(cursor, "owned")

    def empty() raises -> Optional[Entry]:
        return None

    def broken() raises -> Optional[Entry]:
        raise Error("source failed")

    for key in [2, -1]:
        last = key
        cursor = 0
        var state = RecordDiffer[Int, String]()
        with assert_raises(contains="limit"):
            _ = state.read(next_row, empty, -1)
        assert_equal(cursor, 0)
        var batch = state.read(next_row, empty, 1)
        assert_equal(cursor, 2)
        with assert_raises(contains="order"):
            _ = state.read(next_row, empty, 1)
        assert_equal(batch[0].before.value(), "owned")
        assert_equal(batch[0].key, 1)
        with assert_raises(contains="failed"):
            _ = state.read(next_row, empty, 1)
        var reverse = RecordDiffer[Int, String]()
        cursor = 0
        with assert_raises(contains="order"):
            _ = reverse.read(empty, next_row, 4)
        assert_equal(cursor, 3)
    var other = RecordDiffer[Int, String]()
    with assert_raises(contains="source failed"):
        _ = other.read(empty, broken, 1)


def test_differ_preserves_present_optional_payloads() raises:
    comptime Row = MapEntry[String, Optional[Int]]
    var left: List[Row] = [
        Row("a", None),
        Row("c", None),
        Row("d", 7),
        Row("e", None),
    ]
    var right: List[Row] = [
        Row("b", None),
        Row("c", 9),
        Row("d", None),
        Row("e", None),
    ]
    var x = 0
    var y = 0

    def before() raises {left, mut x} -> Optional[Row]:
        if x == len(left):
            return None
        x += 1
        return left[x - 1].copy()

    def after() raises {right, mut y} -> Optional[Row]:
        if y == len(right):
            return None
        y += 1
        return right[y - 1].copy()

    var state = RecordDiffer[String, Optional[Int]]()
    var events = state.read(before, after, Int.max)
    left.clear()
    right.clear()
    assert_true(state.done())
    assert_equal(len(events), 4)
    assert_equal(events[0].key, "a")
    assert_equal(events[0].kind(), ChangeKind.remove)
    assert_true(Bool(events[0].before) and not events[0].before.value())
    assert_equal(events[1].key, "b")
    assert_equal(events[1].kind(), ChangeKind.insert)
    assert_true(Bool(events[1].after) and not events[1].after.value())
    assert_equal(events[2].key, "c")
    assert_equal(events[2].kind(), ChangeKind.update)
    assert_true(not events[2].before.value())
    assert_equal(events[2].after.value().value(), 9)
    assert_equal(events[3].key, "d")
    assert_equal(events[3].kind(), ChangeKind.update)
    assert_equal(events[3].before.value().value(), 7)
    assert_true(not events[3].after.value())


@fieldwise_init
struct _TrackedValue(Copyable, Equatable, Movable):
    var number: Int
    var counts: ArcPointer[List[Int]]

    def __init__(out self, *, copy: Self):
        self.number = copy.number
        self.counts = copy.counts.copy()
        self.counts[][0] += 1

    def __deinit__(deinit self):
        self.counts[][1] += 1

    def __eq__(self, other: Self) -> Bool:
        return self.number == other.number


def _count_change_copies(counts: ArcPointer[List[Int]]) raises:
    comptime Entry = MapEntry[Int, _TrackedValue]
    var a = 0
    var b = 0

    def old() raises {mut a, counts} -> Optional[Entry]:
        if a == 1024:
            return None
        a += 1
        var k = 0 if a == 1 else a
        return Entry(k, _TrackedValue(k, counts.copy()))

    def new() raises {mut b, counts} -> Optional[Entry]:
        if b == 1024:
            return None
        b += 1
        return Entry(b, _TrackedValue(b + Int(b == 1024), counts.copy()))

    var state = RecordDiffer[Int, _TrackedValue]()
    var initial = state.read(old, new, 2)
    assert_equal(counts[][0], 2)
    assert_equal(len(initial), 2)
    var middle = state.read(old, new, 1022)
    assert_equal(len(middle), 0)
    assert_equal(counts[][0], 2)
    assert_true(not state.done())
    var final = state.read(old, new, 1)
    assert_true(state.done())
    assert_equal(len(final), 1)
    assert_equal(counts[][0], 4)
    with assert_raises(contains="negative"):
        _ = state.read(old, new, -1)
    assert_true(state.done())
    assert_equal(initial[0].before.value().number, 0)
    assert_equal(initial[1].after.value().number, 1)
    assert_equal(final[0].before.value().number, 1024)
    assert_equal(final[0].after.value().number, 1025)


def test_differ_copies_payloads_only_for_events() raises:
    var counts = ArcPointer[List[Int]](List[Int](length=2, fill=0))
    _count_change_copies(counts)
    assert_equal(counts[][0], 4)
    assert_equal(counts[][1], 2048 + 4)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
