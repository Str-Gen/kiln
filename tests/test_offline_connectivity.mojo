from std.collections import Deque
from std.sys import size_of
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    ConnectivityAnswer,
    ConnectivityEvent,
    ConnectivityOp,
    RollbackDisjointSet,
    offline_connectivity,
)

from datastructures.offline_connectivity import _offline_connectivity

comptime E = ConnectivityEvent
comptime Op = ConnectivityOp


def _same(a: List[ConnectivityAnswer], b: List[ConnectivityAnswer]) raises:
    assert_equal(len(a), len(b))
    for i in range(len(a)):
        assert_equal(a[i].time, b[i].time)
        assert_equal(a[i].connected, b[i].connected)
        assert_equal(a[i].size_u, b[i].size_u)
        assert_equal(a[i].size_v, b[i].size_v)
        assert_equal(a[i].component_count, b[i].component_count)


def _check(n: Int, events: List[E]) raises:
    var answers = offline_connectivity(n, events)
    _same(answers, _offline_connectivity[0](n, events))
    _same(answers, _offline_connectivity[4](n, events))
    var live = List[Tuple[Int, Int]]()
    var q = 0
    for t in range(len(events)):
        var e = events[t]
        if e.kind == Op.add:
            live.append((e.u, e.v))
        elif e.kind == Op.remove:
            var i = 0
            while i < len(live):
                var a = live[i]
                if (a[0] == e.u and a[1] == e.v) or (
                    a[0] == e.v and a[1] == e.u
                ):
                    break
                i += 1
            assert_true(i < len(live))
            _ = live.pop(i)
        else:
            # Rebuild by BFS on the current raw multiset, no lifetime pairing.
            var group = List[Int](length=n, fill=-1)
            var sizes = List[Int](length=n, fill=0)
            var count = 0
            for root in range(n):
                if group[root] >= 0:
                    continue
                count += 1
                group[root] = root
                var queue = Deque[Int]()
                queue.append(root)
                while len(queue):
                    var u = queue.popleft()
                    sizes[root] += 1
                    for a in live:
                        if u != a[0] and u != a[1]:
                            continue
                        var v = a[1] if u == a[0] else a[0]
                        if group[v] == -1:
                            group[v] = root
                            queue.append(v)
            assert_true(q < len(answers))
            var result = answers[q]
            assert_equal(result.time, t)
            assert_equal(result.component_count, count)
            assert_equal(result.connected, group[e.u] == group[e.v])
            assert_equal(result.size_u, sizes[group[e.u]])
            assert_equal(result.size_v, sizes[group[e.v]])
            q += 1
    assert_equal(q, len(answers))


def test_short_lifetimes_and_reversed_deletions() raises:
    _check(0, [])
    for code in range(59049):
        var log = List[E]()
        var rest = code
        var live = List[Int](length=3, fill=0)
        var valid = True
        for _ in range(5):
            var a = rest % 3
            var b = (a + 1) % 3
            var op = (rest // 3) % 3
            rest //= 9
            if op == 0:
                live[a] += 1
                log.append(E(Op.add, a, b))
            elif op == 1:
                if not live[a]:
                    valid = False
                    break
                live[a] -= 1
                log.append(E(Op.remove, b, a))
            else:
                log.append(E(Op.query, a, b))
        if valid:
            _check(4, log)


def test_overlapping_and_reopened_intervals() raises:
    var s = UInt64(3001)
    var log = List[E]()
    var live = List[Tuple[Int, Int]]()
    for i in range(2049):
        s = s * 6364136223846793005 + 1442695040888963407
        var x = Int(s >> 32)
        var a = x % 11
        var b = (x >> 10) % 11
        if i % 3 == 0:
            log.append(E(Op.query, a, b))
        elif len(live) and ((x >> 7) % 2 or len(live) >= 64):
            var old = live.pop(x % len(live))
            log.append(E(Op.remove, old[1], old[0]))
        else:
            live.append((a, b))
            log.append(E(Op.add, a, b))
    _check(13, log)
    var repeated: List[E] = [
        E(Op.add, 0, 0),
        E(Op.query, 0, 0),
        E(Op.remove, 0, 0),
    ]
    for _ in range(8192):
        repeated.append(E(Op.add, 0, 1))
    for _ in range(8192):
        repeated.append(E(Op.remove, 1, 0))
        repeated.append(E(Op.query, 0, 1))
    var result = offline_connectivity(3, repeated)
    assert_equal(len(result), 8193)
    for i in range(8193):
        assert_equal(result[i].connected, i != 8192)
    repeated.clear()
    assert_equal(result[8192].component_count, 3)


def test_late_errors_and_layout() raises:
    var log: List[E] = [E(Op.add, 0, 1), E(Op.query, 0, 1), E(Op.remove, 1, 0)]
    for bad in [
        E(Op.remove, 1, 0),
        E(Op.remove, 0, 0),
        E(Op.add, -1, 1),
        E(Op.query, 0, Int.max),
    ]:
        log.append(bad)
        with assert_raises():
            _ = offline_connectivity(2, log)
        assert_equal(len(log), 4)
        assert_equal(log[3].kind, bad.kind)
        _ = log.pop()
    with assert_raises():
        _ = offline_connectivity(0, [E(Op.query, 0, 0)])
    for n in [-1, Int.max, Int.max // (3 * size_of[Int]()) + 1]:
        with assert_raises():
            _ = offline_connectivity(n, [])
        with assert_raises():
            _ = RollbackDisjointSet(n)


def test_long_path_split_and_restore() raises:
    var n = 4099
    var events = List[E]()
    for i in range(1, n):
        events.append(E(Op.add, i - 1, i))
    events.append(E(Op.query, 0, n - 1))
    for k in range(1, n):
        events.append(E(Op.remove, k, k - 1))
        events.append(E(Op.query, 0, n - 1))
        events.append(E(Op.add, k - 1, k))
        events.append(E(Op.query, n - 1, 0))
    var result = offline_connectivity(n, events)
    assert_equal(len(result), 2 * n - 1)
    assert_equal(result[0].size_u, n)
    for k in range(1, n):
        var split = result[2 * k - 1]
        assert_equal(split.connected, False)
        assert_equal(split.size_u, k)
        assert_equal(split.size_v, n - k)
        assert_equal(split.component_count, 2)
        assert_equal(result[2 * k].connected, True)
        assert_equal(result[2 * k].size_u, n)
        assert_equal(result[2 * k].component_count, 1)


def test_contraction_and_undo_agree_on_larger_logs() raises:
    # Batches of updates between queries, loops, isolates, edges alive for
    # the whole log and a single query after many updates.
    var state = UInt64(3002)
    for shape in range(4):
        for n in [2, 9, 40, 300]:
            var log = List[E]()
            var live = List[Tuple[Int, Int]]()
            if shape == 3:
                for i in range(n - 1):
                    log.append(E(Op.add, i, i + 1))
            for i in range(900):
                state = state * 6364136223846793005 + 1442695040888963407
                var x = Int(state >> 33)
                var a = x % n
                var b = (x >> 9) % n
                var ask = i % 2 == 0
                if shape == 1:
                    ask = i % 90 == 0
                elif shape == 2:
                    ask = i == 899
                if ask:
                    log.append(E(Op.query, a, b))
                elif live and (x >> 20) % 5 < 2:
                    var old = live.pop((x >> 5) % len(live))
                    log.append(E(Op.remove, old[1], old[0]))
                else:
                    live.append((a, b))
                    log.append(E(Op.add, a, b))
            _check(n, log)
            _same(
                offline_connectivity(n, log), _offline_connectivity[64](n, log)
            )


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
