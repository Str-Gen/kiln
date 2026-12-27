from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import VariantCollection, on_segment
from lifetime_probe import LifetimeProbe


def test_fully_enumerated_retention() raises:
    comptime Rows = VariantCollection[Int, String]
    for mask in range(256):
        var rows = Rows()
        var a = List[Int]()
        var b = List[String]()
        for j in range(8):
            rows.append[0](j)
            rows.append[1](String(j))
            if not (mask & (1 << j)):
                a.append(j)
            if j % 2:
                b.append(String(j))
        var calls = ArcPointer[Int](0)

        def number(value: Int) {mask, calls} -> Bool:
            calls[] += 1
            return (mask & (1 << value)) != 0

        def label(value: String) {calls} -> Bool:
            calls[] += 1
            return Int(value.as_bytes()[0]) % 2 == 0

        assert_equal(
            rows.remove_if(on_segment(number), on_segment(label)),
            16 - len(a) - len(b),
        )
        assert_equal(calls[], 16)
        for k in range(len(a)):
            assert_equal(rows.segment[0]()[k], a[k])
        for k in range(len(b)):
            assert_equal(rows.segment[1]()[k], b[k])


def test_lifetimes_and_reuse() raises:
    comptime Rows = VariantCollection[Int, LifetimeProbe]
    var count = ArcPointer(List[Int](length=33, fill=0))
    var moves = ArcPointer[Int](0)
    var rows = Rows()

    def skip(value: LifetimeProbe) -> Bool:
        return value.id % 3 == 0

    def retain(value: Int) -> Bool:
        return False

    assert_equal(rows.remove_if(on_segment(retain), on_segment(skip)), 0)
    for i in range(32):
        rows.append[1](LifetimeProbe(i, count, moves))
    assert_equal(rows.remove_if(on_segment(retain), on_segment(skip)), 11)
    for i in range(32):
        assert_equal(count[][i], Int(i % 3 == 0))
    rows.append[1](LifetimeProbe(32, count, moves))
    assert_equal(rows.remove_if(on_segment(retain), on_segment(skip)), 0)
    assert_equal(rows.segment[1]()[21].id, 32)
    rows.clear()
    for v in count[]:
        assert_equal(v, 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()


def test_extract_without_copying() raises:
    comptime Rows = VariantCollection[Int, LifetimeProbe]
    var count = ArcPointer(List[Int](length=31, fill=0))
    var moves = ArcPointer[Int](0)
    var rows = Rows()

    def odd(value: LifetimeProbe) -> Bool:
        return value.id % 2 != 0

    def neg(value: Int) -> Bool:
        return value < 0

    for i in range(31):
        rows.append[1](LifetimeProbe(i, count, moves))
        rows.append[0](i - 10)
    var matches = rows.extract_if(on_segment(neg), on_segment(odd))
    assert_equal(len(matches), 25)
    assert_equal(len(rows), 37)
    for i in range(15):
        assert_equal(matches.segment[1]()[i].id, 2 * i + 1)
        assert_equal(rows.segment[1]()[i].id, 2 * i)
    for v in count[]:
        assert_equal(v, 0)
    matches.clear()
    for i in range(31):
        assert_equal(count[][i], i % 2)
    rows.clear()
    for v in count[]:
        assert_equal(v, 1)
