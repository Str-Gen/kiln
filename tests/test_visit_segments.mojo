from std.testing import TestSuite, assert_equal
from std.memory import ArcPointer
from datastructures import VariantCollection, on_segment
from lifetime_probe import LifetimeProbe


def test_declaration_order_and_empties() raises:
    comptime Items = VariantCollection[Int, Bool, String, Float64]
    var rows = Items()
    var trace = ArcPointer(List[String]())

    def numbers(x: Int) {trace}:
        trace[].append(String("int ", x))

    def flags(x: Bool) {trace}:
        trace[].append("flag")

    def words(x: String) {trace}:
        trace[].append(String("str ", x))

    def real(x: Float64) {trace}:
        trace[].append("real")

    rows.visit(
        on_segment(numbers),
        on_segment(flags),
        on_segment(words),
        on_segment(real),
    )
    rows.append[2]("last")
    rows.append[0](7)
    rows.append[0](12)
    rows.append[2]("next")
    rows.visit(
        on_segment(numbers),
        on_segment(flags),
        on_segment(words),
        on_segment(real),
    )
    var expected: List[String] = ["int 7", "int 12", "str last", "str next"]
    assert_equal(trace[], expected)


def test_borrowed_visits() raises:
    comptime Items = VariantCollection[LifetimeProbe, Int]
    var count = ArcPointer(List[Int](length=21, fill=0))
    var moves = ArcPointer[Int](0)
    var rows = Items()
    for j in range(21):
        rows.append[0](LifetimeProbe(j, count, moves))
        rows.append[1](2 * j)
    var total = ArcPointer[Int](0)

    def probes(value: LifetimeProbe) {total}:
        total[] += value.id

    def integers(value: Int) {total}:
        total[] += value

    var prev = moves[]
    rows.visit(on_segment(probes), on_segment(integers))
    assert_equal(total[], 630)
    assert_equal(moves[], prev)
    assert_equal(len(rows), 42)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
