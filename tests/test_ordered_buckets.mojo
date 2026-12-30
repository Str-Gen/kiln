"""Use independent ranks to locate keys between possibly repeated cuts."""

from std.testing import TestSuite, assert_equal
from datastructures import OrderedSplitters, SampleSplitters
from sample_order_model import Order, SampleTag, ordered_model, rank


def test_ragged_cuts() raises:
    comptime for mode in range(3):
        var probes = List[SampleTag]()
        for x in range(93):
            probes.append(SampleTag(x, x + 500))
        var cuts = List[SampleTag]()
        for n in range(44):
            ordered_model[mode](cuts)
            var plan = OrderedSplitters[Order[mode]](cuts=cuts)
            var expected = List[Int](length=n + 1, fill=0)
            for x in probes:
                var pos = 0
                for cut in cuts:
                    pos += Int(rank[mode](cut.key) < rank[mode](x.key))
                assert_equal(plan.bucket(x), pos)
                expected[pos] += 1
            assert_equal(plan.counts(probes), expected)
            assert_equal(
                plan.counts(List[SampleTag]()), List[Int](length=n + 1, fill=0)
            )
            cuts.append(SampleTag((n * 17 + 3) % 31, n))


def test_equivalent_boundaries() raises:
    var cuts = [
        SampleTag(5, 0),
        SampleTag(12, 1),
        SampleTag(2, 2),
        SampleTag(7, 3),
    ]
    var plan = OrderedSplitters[Order[2]](cuts=cuts)
    var rows = [
        SampleTag(0, 0),
        SampleTag(1, 1),
        SampleTag(17, 2),
        SampleTag(3, 3),
    ]
    assert_equal(plan.counts(rows), [1, 2, 0, 0, 1])


def test_scalar_parity() raises:
    var rows = List[SampleTag]()
    var keys = List[Int]()
    for i in range(137):
        keys.append((i * 919) % 13)
        rows.append(SampleTag(keys[i], i))
    comptime for mode in range(2):
        for size in [1, 3, 9, 17, 99]:
            var numeric = SampleSplitters[Int, descending=mode == 1](keys, size)
            var custom = OrderedSplitters[Order[mode]](rows, size)
            assert_equal(numeric.counts(keys), custom.counts(rows))
            for row in rows:
                assert_equal(custom.bucket(row), numeric.bucket(row.key))


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
