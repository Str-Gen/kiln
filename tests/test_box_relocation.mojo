from std.memory import ArcPointer, bitcast
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import Box, RTree, SpatialRecord, BoxMove, packed_r_tree
from datastructures.ball_tree import Point
from test_r_tree import audit, box2, check

comptime Move = BoxMove[2]
comptime Record = SpatialRecord[Int, 2]


def _snapshot[M: Int](t: RTree[Int, 2, M]) -> List[Int]:
    var result = List[Int]()
    result.append(t._root)
    result.append(t._next_id)
    result.append(len(t))
    for node in t._nodes:
        result.append(node.level)
        result.append(len(node.entries))
        for e in node.entries:
            result.append(e.child)
            if e.record:
                result.append(e.record.value().id)
                result.append(e.record.value().value)
            for d in range(2):
                result.append(Int(e.box.low[d]))
                result.append(Int(e.box.high[d]))
    for slot in t._free:
        result.append(slot)
    return result^


def test_preflight_and_rollback() raises:
    var t = RTree[Int, 2, 4]()
    t.relocate([])
    with assert_raises():
        t.relocate([Move(0, box2(1, 1))])
    for i in range(128):
        _ = t.insert(box2(i, 0), i + 1)
    for i in range(20):
        assert_true(t.remove(i))
    var before = _snapshot(t)
    var requests: List[Move] = [
        Move(22, box2(9, 8)),
        Move(37, box2(-1, 5)),
        Move(47, box2(9, 8)),
    ]
    for id in [Int.min, -1, 0, 19, 22, 47, 128, Int.max]:
        requests.append(Move(id, box2(9, 8)))
        with assert_raises():
            t.relocate(requests)
        assert_equal(_snapshot(t), before)
        audit(t)
        _ = requests.pop()
    for x in [
        bitcast[DType.float64](UInt64(0x7FF8000000000000)),
        bitcast[DType.float64](UInt64(0x7FF0000000000000)),
        Float64(-1),
    ]:
        requests.append(Move(23, Box[2]([0, 0], [1, x])))
        with assert_raises():
            t.relocate(requests)
        assert_equal(_snapshot(t), before)
        audit(t)
        _ = requests.pop()
    var saved = t.query(box2(22, 0))
    t.relocate(requests)
    requests[0].box.low[0] = 100
    audit(t)
    assert_equal(t.query(box2(9, 8))[0].box.low[0], 9.0)
    assert_equal(saved[0].box.low[0], 22.0)
    assert_equal(t.insert(box2(0, 0), 0), 128)


def _cycles[M: Int]() raises:
    var boxes = List[Box[2]]()
    var keys = List[Int]()
    var model = List[Record]()
    for i in range(129):
        var box = box2(i % 13, i % 7, i % 3, i % 4)
        boxes.append(box.copy())
        keys.append(i)
        model.append(Record(i, box^, i))
    var tree = packed_r_tree[M](boxes, keys)
    var state = UInt64(5901)
    var freed = False
    var reused = False
    for step in range(96):
        if step % 12 < 6:
            for _ in range(12):
                var dead = model.pop(0)
                assert_true(tree.remove(dead.id))
            freed = freed or len(tree._free) > 0
        else:
            for j in range(12):
                var prior = len(tree._free)
                var box = box2(step, j, 1, 1)
                var id = tree.insert(box, tree._next_id)
                model.append(Record(id, box^, id))
                reused = reused or len(tree._free) < prior
        var changes = List[Move]()
        for i in range(len(model)):
            state = state * 6364136223846793005 + 1442695040888963407
            if step % 5 == 0 or Int(state >> 32) % 7 == 0:
                var b = box2(
                    Int(state >> 32) % 23,
                    Int(state >> 16) % 31,
                    step % 4,
                    i % 5,
                )
                model[i].box = b.copy()
                changes.append(Move(model[i].id, b^))
        changes.reverse()
        var free = tree._free.copy()
        var next_id = tree._next_id
        var slots = len(tree._nodes)
        tree.relocate(changes)
        assert_equal(tree._free, free)
        assert_equal(tree._next_id, next_id)
        assert_equal(len(tree._nodes), slots)
        audit(tree)
        var rebuilt = RTree[Int, 2, M]()
        for row in model:
            _ = rebuilt.insert(row.box, row.id)
        var w = box2(step % 21, step % 13, 8, 7)
        check(tree, model, w)
        var expected = List[Int]()
        for hit in rebuilt.query(w):
            expected.append(hit.value)
        var actual = List[Int]()
        for hit in tree.query(w):
            actual.append(hit.id)
        sort(expected)
        sort(actual)
        assert_equal(actual, expected)
        var p = Point[2]([3, 5])
        var original = tree.knn_intersecting(p, w, 8)
        var fresh = rebuilt.knn_intersecting(p, w, 8)
        assert_equal(len(original.records), len(fresh.records))
        for i in range(len(original.records)):
            assert_equal(original.records[i].id, fresh.records[i].value)
    assert_true(freed and reused)


def test_refit_against_fresh_insertions() raises:
    _cycles[4]()
    _cycles[7]()
    _cycles[16]()


@fieldwise_init
struct _Tracked(Copyable, Movable):
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.copies = copy.copies
        self.copies[] += 1


def test_no_payload_copies_at_id_exhaustion() raises:
    var copies = ArcPointer(0)
    var t = RTree[_Tracked, 1, 4]()
    var requests = List[BoxMove[1]]()
    for i in range(129):
        _ = t.insert(Box[1]([0], [1]), _Tracked(copies))
        requests.append(BoxMove[1](i, Box[1]([-1.79e308], [1.79e308])))
    t._next_id = Int.max
    copies[] = 0
    t.relocate(requests)
    assert_equal(copies[], 0)
    assert_equal(t._next_id, Int.max)
    audit(t)
    assert_equal(len(t.query(Box[1]([1.79e308], [1.79e308]))), 129)


def test_few_moves_in_a_large_tree() raises:
    # Small batches refit single paths, larger ones the whole tree.
    comptime n = 1500
    var tree = RTree[Int, 2, 4]()
    var model = List[Record]()
    for i in range(n):
        var box = box2(i % 41, i % 37, i % 3, i % 2)
        model.append(Record(i, box.copy(), i))
        _ = tree.insert(box, i)
    var state = UInt64(5902)
    for step in range(120):
        var changes = List[Move]()
        var count = [1, 2, 9, 40, 60, 700][step % 6]
        var first = step * 13 % n
        for i in range(count):
            state = state * 6364136223846793005 + 1442695040888963407
            # Neighboring IDs share leaves and strides do not.
            var at = (first + i * (1 if step % 4 < 2 else 2)) % n
            var b = box2(
                Int((state >> 32) % 60) - 9,
                Int((state >> 40) % 60) - 9,
                Int(state >> 62),
                1,
            )
            model[at].box = b.copy()
            changes.append(Move(model[at].id, b^))
        tree.relocate(changes)
        audit(tree)
        check(tree, model, box2(step % 40, step % 31, 5, 5))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
