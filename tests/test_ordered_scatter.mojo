"""Check bucket offsets, stability and rollback independently of sorting."""

from std.collections import MutSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import OrderedSplitters
from lifetime_probe import LifetimeProbe
from sample_order_model import Order, SampleTag, ordered_model, rank


def test_stable_filter() raises:
    comptime for mode in range(3):
        var cuts = List[SampleTag]()
        for i in [3, 5, 0, 3, 18, 12]:
            cuts.append(SampleTag(i, len(cuts)))
        ordered_model[mode](cuts)
        var plan = OrderedSplitters[Order[mode]](cuts=cuts)
        for n in range(72):
            var data = List[SampleTag]()
            for i in range(-1, n + 1):
                data.append(SampleTag((i + 2) * 29 % 23, i))
            var expected = List[Int]()
            var stops: List[Int] = [0]
            for b in range(len(cuts) + 1):
                for i in range(n):
                    var x = rank[mode](data[i + 1].key)
                    var label = 0
                    for cut in cuts:
                        label += Int(rank[mode](cut.key) < x)
                    if label == b:
                        expected.append(i)
                stops.append(len(expected))
            var actual = plan.scatter(MutSpan(data)[1 : n + 1])
            assert_equal(actual, stops)
            assert_equal(data[0].tag, -1)
            assert_equal(data[n + 1].tag, n)
            for i in range(n):
                assert_equal(data[i + 1].tag, expected[i])


def test_failure_and_move_only() raises:
    var cuts = [SampleTag(5, 0), SampleTag(12, 1), SampleTag(2, 2)]
    var plan = OrderedSplitters[Order[2]](cuts=cuts)
    for stop in range(18):
        var data = List[LifetimeProbe](capacity=17)
        var moves = ArcPointer(0)
        var drops = ArcPointer(List[Int](length=17, fill=0))
        for i in range(17):
            data.append(LifetimeProbe(i, drops, moves))
        var seen = List[Int]()
        var before = moves[]

        def project(item: LifetimeProbe) raises {mut seen, stop} -> SampleTag:
            seen.append(item.id)
            if item.id == stop:
                raise Error("enough")
            return SampleTag(item.id, item.id)

        if stop < 17:
            with assert_raises(contains="enough"):
                _ = plan.scatter(data, key=project)
            assert_equal(moves[], before)
            for i in range(17):
                assert_equal(data[i].id, i)
        else:
            assert_equal(plan.scatter(data, key=project), [0, 4, 11, 11, 17])
            var index = 0
            for b in [0, 1, 3]:
                for i in range(17):
                    var bucket = 0 if i % 5 == 0 else 1 if i % 5 <= 2 else 3
                    if bucket == b:
                        assert_equal(data[index].id, i)
                        index += 1
        assert_equal(len(seen), min(stop + 1, 17))
        for i in range(len(seen)):
            assert_equal(seen[i], i)
        assert_equal(drops[], List[Int](length=17, fill=0))
        _ = data^
        assert_equal(drops[], List[Int](length=17, fill=1))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
