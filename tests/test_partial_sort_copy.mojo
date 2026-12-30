"""One pass, bounded storage, stable order and zero consumption."""
from std.collections import BinaryHeap
from std.iter import Iterator, StopIteration
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import partial_sort_copy, SelectionError


@fieldwise_init
struct _Feed(Iterator):
    comptime Element = Int

    var input: List[Int]
    var cursor: Int
    var calls: Int

    def __next__(mut self) raises StopIteration -> Int:
        self.calls += 1
        if self.cursor == len(self.input):
            raise StopIteration()
        self.cursor += 1
        return self.input[self.cursor - 1]


def test_empty_zero_and_invalid_are_distinct() raises:
    var values: List[Int] = [5, 0, 4]
    var source = _Feed(values.copy(), 0, 0)
    with assert_raises(error=SelectionError.invalid_count):
        _ = partial_sort_copy(source, -1)
    with assert_raises(error=SelectionError.invalid_count):
        _ = partial_sort_copy[width=8](Span(values), -1)
    assert_equal(partial_sort_copy(source, 0), List[Int]())
    assert_equal(source.calls, 0)
    assert_equal(source.cursor, 0)
    var want: List[Int] = [0, 4, 5]
    assert_equal(partial_sort_copy(source, Int.max), want)
    assert_equal(source.calls, 4)
    assert_equal(source.cursor, 3)
    assert_equal(partial_sort_copy(source, 8), List[Int]())
    assert_equal(source.calls, 5)
    assert_equal(partial_sort_copy(Span(values), Int.max), want)


def _prefix(data: List[Int], k: Int) -> List[Int]:
    var a = data.copy()
    sort(a)
    var out = List[Int]()
    out.extend(Span(a)[: min(k, len(a))])
    return out^


def _check(data: List[Int], k: Int) raises:
    var want = _prefix(data, k)
    var heap = BinaryHeap[Int]()
    if k:
        for x in data:
            if len(heap) < k:
                heap.push(x)
            elif x < heap.peek():
                _ = heap.pop()
                heap.push(x)
        for i in range(len(want) - 1, -1, -1):
            assert_equal(heap.pop(), want[i])
    var src = _Feed(data.copy(), 0, 0)
    assert_equal(partial_sort_copy(src, k), want)
    assert_equal(src.calls, len(data) + 1 if k else 0)
    var a: List[Int] = [91]
    a.extend(data.copy())
    a.append(92)
    var before = a.copy()
    comptime for w in [1, 2, 4, 8, 16]:
        assert_equal(
            partial_sort_copy[width=w](Span(a)[1 : 1 + len(data)], k), want
        )
    assert_equal(a, before)


def test_ordered_reverse_duplicates_and_vector_tails() raises:
    for n in [0, 1, 2, 3, 7, 8, 9, 15, 16, 17, 31, 32, 33, 65, 257, 1031]:
        for m in range(5):
            var data = List[Int]()
            for i in range(n):
                if m == 0:
                    data.append(i)
                elif m == 1:
                    data.append(n - i)
                elif m == 2:
                    data.append((i * 317 + 23) % 17 - 8)
                elif m == 3:
                    data.append(Int.max if i % 2 else Int.min)
                else:
                    data.append(7)
            for k in [0, 1, 2, 7, 16, n // 2, n, max(n + 5, 37)]:
                _check(data, k)


@fieldwise_init
struct _Row(Copyable, Movable):
    var rank: Int
    var id: Int
    var label: String


def test_stable_descending_boundary() raises:
    var rows = List[_Row]()
    for i in range(301):
        rows.append(_Row((i * 37) % 9, i, String(i)))

    def better(a: _Row, b: _Row) -> Bool:
        return a.rank > b.rank

    var want = rows.copy()
    sort[stable=True](want, better)
    for k in [1, 7, 32, 33, 34, 65, 177, 301, 302]:
        var source = iter(rows.copy())
        var streamed = partial_sort_copy(source, k, better)
        var copied = partial_sort_copy(Span(rows), k, better)
        assert_equal(len(copied), min(k, len(want)))
        assert_equal(len(streamed), len(copied))
        for i in range(len(copied)):
            assert_equal(copied[i].id, want[i].id)
            assert_equal(streamed[i].id, want[i].id)
            assert_equal(streamed[i].label, String(want[i].id))


@fieldwise_init
struct _Token(Movable):
    var ordinal: Int


@fieldwise_init
struct _OwnedFeed(Iterator):
    comptime Element = _Token
    var n: Int

    def __next__(mut self) raises StopIteration -> _Token:
        if self.n <= 0:
            raise StopIteration()
        self.n -= 1
        return _Token(self.n)


def test_moves_records_from_one_shot_source() raises:
    var it = _OwnedFeed(4096)
    var out = partial_sort_copy(
        it, 13, lambda a, b: a.ordinal % 7 < b.ordinal % 7
    )
    assert_equal(it.n, 0)
    assert_equal(len(out), 13)
    for i in range(len(out)):
        assert_equal(out[i].ordinal, 4095 - i * 7)


def test_waiting_records_and_linear_comparisons() raises:
    for k in [1, 2, 3, 31, 32, 33, 40, 100]:
        # Counts around the first and second selection of waiting records.
        var group = max(k, 32)
        for extra in [-1, 0, 1, group - 1, group, group + 1, 2 * group + 1]:
            var rows = List[_Row]()
            for i in range(k + extra):
                rows.append(_Row((k + extra - i) // 3, i, String(i)))
            var want = rows.copy()
            sort[stable=True](want, lambda a, b: a.rank < b.rank)
            var got = partial_sort_copy(
                Span(rows), k, lambda a, b: a.rank < b.rank
            )
            assert_equal(len(got), min(k, len(want)))
            for i in range(len(got)):
                assert_equal(got[i].id, want[i].id)
    # Every record displaces an earlier one here.
    var n = 60000
    var falling = List[Int]()
    for i in range(n):
        falling.append(n - i)
    for k in [1, 50, 1500]:
        var calls = 0

        def counted(a: Int, b: Int) {mut calls} -> Bool:
            calls += 1
            return a < b

        var got = partial_sort_copy(Span(falling), k, counted)
        assert_equal(got[k - 1], k)
        assert_true(calls < 10 * n)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
