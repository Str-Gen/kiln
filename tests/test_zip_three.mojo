"""Borrowed heterogeneous triples, independent origins and policy checks."""
from std.collections import ImmSpan, MutSpan
from std.iter import zip
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import StridedView, ViewError, zip_three, ZipPolicy


def test_all_lengths() raises:
    var a = List[Int]()
    var b = List[String]()
    var c = List[UInt8]()
    for i in range(12):
        a.append(i + 1)
        b.append(String(i))
        c.append(UInt8(19 * i))
    for x in range(11):
        for y in range(11):
            for z in range(11):
                var u = ImmSpan(a)[1 : x + 1]
                var v = ImmSpan(b)[2 : y + 2]
                var w = ImmSpan(c)[:z]
                var rows = zip_three(u, v, w)
                assert_equal(len(rows), min(x, min(y, z)))
                var it = rows.__iter__()
                var i = 0
                for l, m, r in zip(u, v, w):
                    assert_equal(it.bounds()[0], len(rows) - i)
                    var row = next(it)
                    assert_equal(row.first(), l)
                    assert_equal(row.second(), m)
                    assert_equal(row.third(), r)
                    assert_equal(rows[i].first(), l)
                    assert_equal(rows[i].second(), m)
                    assert_equal(rows[i].third(), r)
                    i += 1
                assert_equal(i, len(rows))
                for _ in range(2):
                    with assert_raises():
                        _ = next(it)
                    assert_equal(it.bounds()[1].value(), 0)
                for pos in [Int.min, -1, i, Int.max]:
                    with assert_raises(error=ViewError.index_out_of_bounds):
                        _ = rows[pos]
                if x == y and y == z:
                    assert_equal(
                        len(zip_three(u, v, w, policy=ZipPolicy.equal)), x
                    )
                else:
                    with assert_raises(error=ViewError.length_mismatch):
                        _ = zip_three(u, v, w, policy=ZipPolicy.equal)


@fieldwise_init
struct _Record(Movable):
    var id: Int


def test_separate_origins_and_move_only() raises:
    var records = List[_Record]()
    for i in range(11):
        records.append(_Record(i))
    var flags: List[Int] = [2, 3, 5, 7]
    var totals: List[Int] = [0, 0, 0, 0, 0, 0, 0, 0]
    var a = StridedView(MutSpan(records), 3, start=1).reversed()
    var b = StridedView(ImmSpan(flags), 1)
    var c = StridedView(MutSpan(totals), 2, start=1)
    var triples = zip_three(a, b, c, policy=ZipPolicy.equal)
    var alias = triples.copy()
    for row in triples:
        row.third() = row.first().id * row.second()
        row.first().id += 9
    var first = alias[0]
    first.third() += first.first().id
    assert_equal(totals, [0, 39, 0, 21, 0, 20, 0, 7])
    for i in range(len(records)):
        assert_equal(records[i].id, i + 9 if i % 3 == 1 else i)


def test_same_input_and_owned_cursor() raises:
    var a: List[Int] = [2, 4, 6, 8, 10]
    var s = ImmSpan(a)
    var view = zip_three(s, s[1:], s[2:])
    var it = view^.__iter__()
    for _ in range(3):
        var row = next(it)
        assert_equal(row.first() + row.third(), row.second() * 2)
    assert_equal(it.bounds()[0], 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
