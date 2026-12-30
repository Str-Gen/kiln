"""Cancel or fail on each event and verify the exact delivered prefix."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_false
from datastructures import BFSEvent, BFSEventKind, DirectedGraph, bfs_events
from bfs_event_model import Arcs, graph_from, model, check


def test_prefixes() raises:
    var edges: Arcs = [
        (0, 0),
        (0, 1),
        (0, 1),
        (0, 2),
        (1, 3),
        (2, 3),
        (3, 1),
        (3, 3),
        (2, 0),
    ]
    var g = graph_from(5, edges)
    var all = model(5, 0, edges)
    for count in range(1, len(all) + 2):
        var expected = List[BFSEvent]()
        for i in range(min(count, len(all))):
            expected.append(all[i])
        var seen = List[BFSEvent]()

        def stop(e: BFSEvent) {mut seen, count} -> Bool:
            seen.append(e)
            return len(seen) != count

        assert_equal(bfs_events(g, 0, stop), count > len(all))
        check(seen, expected)
        if count <= len(all):
            var attempted = List[BFSEvent]()

            def fail(e: BFSEvent) raises {mut attempted, count} -> Bool:
                attempted.append(e)
                if len(attempted) == count:
                    raise Error("visitor")
                return True

            with assert_raises(contains="visitor"):
                _ = bfs_events(g, 0, fail)
            check(attempted, expected)


struct _Fault(DirectedGraph):
    def __init__(out self):
        pass

    def vertex_count(self) -> Int:
        return 2

    def out_degree(self, u: Int) raises -> Int:
        if u == 1:
            raise Error("late row")
        return 2

    def neighbor_at(self, u: Int, i: Int) raises -> Int:
        if i == 1:
            raise Error("late neighbor")
        return 1


def test_only_before_fault() raises:
    var seen = List[BFSEvent]()

    def accept(e: BFSEvent) {mut seen} -> Bool:
        seen.append(e)
        return True

    def first(e: BFSEvent) -> Bool:
        return e.kind != BFSEventKind.examine_edge

    assert_false(bfs_events(_Fault(), 0, first))
    with assert_raises(contains="late neighbor"):
        _ = bfs_events(_Fault(), 0, accept)
    assert_equal(len(seen), 7)
    assert_equal(seen[6].kind, BFSEventKind.discover)
    assert_equal(seen[6].vertex, 1)


def test_invalid_no_effects() raises:
    var calls = 0

    def count(e: BFSEvent) {mut calls} -> Bool:
        calls += 1
        return True

    for source in [-1, 2, Int.max]:
        with assert_raises():
            _ = bfs_events(_Fault(), source, count)
    assert_equal(calls, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
