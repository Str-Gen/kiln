"""Compare stable distribution against repeated filters, including moves."""
from std.collections import MutSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import SampleSplitters
from lifetime_probe import LifetimeProbe


def _check[desc: Bool](data: List[Int], cuts: List[Int]) raises:
    var plan = SampleSplitters[Int, descending=desc](cuts=cuts)
    var expected = List[Int]()
    var offsets: List[Int] = [0]
    for b in range(len(cuts) + 1):
        for item in data:
            var rank = 0
            for cut in cuts:
                if cut > item if desc else cut < item:
                    rank += 1
            if rank == b:
                expected.append(item)
        offsets.append(len(expected))
    var values: List[Int] = [Int.min]
    values.extend(data.copy())
    values.append(Int.max)
    var actual = plan.scatter(MutSpan(values)[1 : len(values) - 1])
    assert_equal(actual, offsets)
    assert_equal(values[0], Int.min)
    assert_equal(values[len(values) - 1], Int.max)
    for i in range(len(expected)):
        assert_equal(values[i + 1], expected[i])


def test_nested_loop_model() raises:
    var data = List[Int]()
    var seed = UInt64(20261230)
    for _ in range(260):
        _check[False](data, List[Int]())
        _check[False](data, [-3, 0, 0, 7])
        _check[True](data, [12, 3, 3, 3, -5])
        seed = seed * 6364136223846793005 + 1442695040888963407
        data.append(Int(seed >> 33) % 19 - 9)


def test_move_only() raises:
    var drops = ArcPointer(List[Int](length=127, fill=0))
    var moves = ArcPointer(0)
    var values = List[LifetimeProbe](capacity=127)
    for i in range(127):
        values.append(LifetimeProbe(i, drops, moves))
    var cuts = [1, 3, 3, 7]
    var plan = SampleSplitters[Int](cuts=cuts)
    var calls = List[Int]()

    def key(item: LifetimeProbe) {mut calls} -> Int:
        calls.append(item.id)
        return (item.id * 13) % 11

    var offsets = plan.scatter(values, key=key)
    assert_equal(len(calls), 127)
    for i in range(127):
        assert_equal(calls[i], i)
    var expected = List[Int]()
    for group in range(5):
        assert_equal(offsets[group], len(expected))
        for i in range(127):
            var x = (i * 13) % 11
            var bucket = 0 if x <= 1 else 1 if x <= 3 else 3 if x <= 7 else 4
            if bucket == group:
                expected.append(i)
    assert_equal(offsets[5], 127)
    for i in range(127):
        assert_equal(values[i].id, expected[i])
        assert_equal(drops[][i], 0)
    _ = values^
    for i in range(127):
        assert_equal(drops[][i], 1)


def test_projection_failure() raises:
    for size in [0, 1, 7]:
        var cuts = List[Int](length=size, fill=3)
        var plan = SampleSplitters[Int](cuts=cuts)
        for stop in range(6):
            var original: List[Int] = [9, 0, 4, 3, 8, 2]
            var values = original.copy()
            var calls = 0

            def project(x: Int) raises {mut calls, stop} -> Int:
                calls += 1
                if calls == stop + 1:
                    raise Error("halt")
                return x

            with assert_raises(contains="halt"):
                _ = plan.scatter(values, key=project)
            assert_equal(values, original)
            assert_equal(calls, stop + 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
