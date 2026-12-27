from std.memory import ArcPointer
from std.testing import (
    TestSuite,
    assert_true,
    assert_false,
    assert_raises,
    assert_equal,
)
from datastructures import LinkedDeque, SlotKey
from lifetime_probe import LifetimeProbe


def _at(keys: List[SlotKey], i: Int) -> Optional[SlotKey]:
    if i == len(keys):
        return None
    return keys[i].copy()


def _check(q: LinkedDeque[Int], order: List[Int]) raises:
    assert_equal(len(q), len(order))
    var forward = q.front_key()
    var backward = q.back_key()
    for i in range(len(order)):
        assert_true(Bool(forward) and Bool(backward))
        assert_equal(q[forward.value()], order[i])
        assert_equal(q[backward.value()], order[len(order) - 1 - i])
        forward = q.next_key(forward.value())
        backward = q.previous_key(backward.value())
    assert_false(Bool(forward) or Bool(backward))


def test_self_all_positions() raises:
    for n in range(9):
        for i in range(n + 1):
            for j in range(n + 1):
                for anchor in range(n + 1):
                    var q = LinkedDeque[Int]()
                    var keys = List[SlotKey]()
                    for k in range(n):
                        keys.append(q.append(k))
                    if j < i:
                        with assert_raises():
                            q.splice_before(
                                _at(keys, anchor), _at(keys, i), _at(keys, j)
                            )
                    else:
                        q.splice_before(
                            _at(keys, anchor), _at(keys, i), _at(keys, j)
                        )
                    var expected = List[Int]()
                    var changed = i < j and (anchor < i or anchor > j)
                    for k in range(n + 1):
                        if changed and k == anchor:
                            for l in range(i, j):
                                expected.append(l)
                        if k < n:
                            assert_equal(q[keys[k]], k)
                            if not changed or k < i or k >= j:
                                expected.append(k)
                    _check(q, expected)


def test_transfer_all_positions() raises:
    for n in range(8):
        for i in range(n + 1):
            for j in range(n + 1):
                for anchor in range(5):
                    var q = LinkedDeque[Int]()
                    var outbox = LinkedDeque[Int]()
                    var keys = List[SlotKey]()
                    var positions = List[SlotKey]()
                    for k in range(n):
                        keys.append(q.append(k))
                    for k in range(4):
                        positions.append(outbox.append(k + 10))
                    _ = outbox.appendleft(-1)
                    _ = outbox.popleft()
                    var keep = List[Int]()
                    var sent = List[Int]()
                    if i > j:
                        with assert_raises():
                            _ = outbox.transfer_before(
                                _at(positions, anchor),
                                q,
                                _at(keys, i),
                                _at(keys, j),
                            )
                    else:
                        var moved = outbox.transfer_before(
                            _at(positions, anchor),
                            q,
                            _at(keys, i),
                            _at(keys, j),
                        )
                        assert_equal(len(moved), j - i)
                        for k in range(i, j):
                            assert_false(q.contains(keys[k]))
                            assert_false(outbox.contains(keys[k]))
                            assert_false(q.contains(moved[k - i]))
                            assert_equal(outbox[moved[k - i]], k)
                    for k in range(n):
                        if k < i or k >= j:
                            keep.append(k)
                            assert_equal(q[keys[k]], k)
                    for k in range(5):
                        if k == anchor:
                            for l in range(i, j):
                                sent.append(l)
                        if k < 4:
                            sent.append(k + 10)
                            assert_equal(outbox[positions[k]], k + 10)
                    _check(q, keep)
                    _check(outbox, sent)
                    for k in range(i, j):
                        _ = q.append(40)
                        assert_false(q.contains(keys[k]))


def test_reject_stale_even_when_empty() raises:
    var src = LinkedDeque[Int]()
    var dst = LinkedDeque[Int]()
    var a = src.append(1)
    var b = dst.append(2)
    var stale = src.append(3)
    _ = src.pop()
    with assert_raises():
        _ = dst.transfer_before(a.copy(), src, None, None)
    with assert_raises():
        _ = dst.transfer_before(None, src, stale.copy(), stale.copy())
    with assert_raises():
        _ = dst.transfer_before(b.copy(), src, a.copy(), stale.copy())
    with assert_raises():
        _ = dst.transfer_before(b.copy(), src, b.copy(), None)
    with assert_raises():
        src.splice_before(b.copy(), None, None)
    with assert_raises():
        src.splice_before(a.copy(), stale.copy(), None)
    with assert_raises():
        src.splice_before(a.copy(), None, b.copy())
    _check(src, [1])
    _check(dst, [2])


def test_transfer_move_only() raises:
    var drops = ArcPointer(List[Int](length=101, fill=0))
    var moves = ArcPointer(0)
    var a = LinkedDeque[LifetimeProbe]()
    var b = LinkedDeque[LifetimeProbe]()
    var keys = List[SlotKey]()
    for i in range(100):
        keys.append(a.append(LifetimeProbe(i, drops, moves)))
    var tail = b.append(LifetimeProbe(100, drops, moves))
    var start = moves[]
    a.splice_before(keys[0].copy(), keys[50].copy(), None)
    assert_equal(moves[], start)
    var first = a.front_key()
    var fresh = b.transfer_before(tail.copy(), a, first, None)
    assert_equal(len(a), 0)
    for i in range(100):
        assert_equal(b[fresh[i]].id, (i + 50) % 100)
        assert_equal(drops[][i], 0)
    var relocated = b^
    assert_equal(relocated.remove(tail).id, 100)
    _ = relocated^
    for v in drops[]:
        assert_equal(v, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
