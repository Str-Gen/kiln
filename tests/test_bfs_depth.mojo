"""Exhaustive cutoffs plus a graph that forbids boundary reads."""
from std.testing import TestSuite, assert_equal, assert_raises, assert_true
from datastructures import (
    BFSEvent,
    BFSEventKind,
    DirectedGraph,
    bfs_events,
    collect_bfs_events,
    CSRGraph,
)
from bfs_event_model import Arcs, graph_from, model, check


def test_all_cutoffs() raises:
    for mask in range(512):
        var edges = Arcs()
        for i in range(9):
            if (mask >> i) & 1:
                edges.append((i % 3, i // 3))
        var g = graph_from(3, edges)
        var csr = CSRGraph(g)
        for root in range(3):
            for d in [0, 1, 2, Int.max]:
                var expected = model(3, root, edges, d)
                check(collect_bfs_events(g, root, depth_limit=d), expected)
                var actual = List[BFSEvent]()

                def save(e: BFSEvent) {mut actual} -> Bool:
                    actual.append(e)
                    return True

                assert_true(bfs_events(csr, root, save, depth_limit=d))
                check(actual, expected)


@fieldwise_init
struct _Fence(DirectedGraph):
    var limit: Int

    def vertex_count(self) -> Int:
        return 64

    def out_degree(self, u: Int) raises -> Int:
        if u >= self.limit:
            raise Error("boundary row")
        return 1

    def neighbor_at(self, u: Int, i: Int) raises -> Int:
        if u >= self.limit or i != 0:
            raise Error("boundary neighbor")
        return u + 1


def test_boundary_unread() raises:
    for d in range(64):
        var seen = collect_bfs_events(_Fence(d), 0, depth_limit=d)
        assert_equal(len(seen), 64 + 3 * (d + 1) + 2 * d)
        assert_equal(seen[len(seen) - 1].kind, BFSEventKind.finish)
        assert_equal(seen[len(seen) - 1].depth, d)
        assert_equal(seen[len(seen) - 1].vertex, d)
        with assert_raises(contains="boundary row"):
            _ = collect_bfs_events(_Fence(d), 0, depth_limit=d + 1)


def test_negative_before_callbacks() raises:
    var calls = 0

    def visit(e: BFSEvent) {mut calls} -> Bool:
        calls += 1
        return True

    for d in [-1, Int.min]:
        with assert_raises():
            _ = collect_bfs_events(_Fence(0), 0, depth_limit=d)
        with assert_raises():
            _ = bfs_events(_Fence(0), 0, visit, depth_limit=d)
    assert_equal(calls, 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
