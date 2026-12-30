"""Heterogeneous notifications are typed, ordered and conversion-atomic."""
from std.os import abort
from std.collections import ImmSpan
from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import (
    OptionError,
    OptionKind,
    OptionSchema,
    OptionSource,
    OptionValues,
    IntegerField,
    BooleanField,
    RealField,
    FieldConverter,
    FieldError,
    on_option,
)


def _values(config: StringSpan) raises -> OptionValues:
    var s = OptionSchema()
    s.add("jobs", "j", default_value=String("2"))
    s.add("level", "l", kind=OptionKind.composing)
    s.add("quiet", "q", kind=OptionKind.flag)
    s.add("weight")
    var sources = List[OptionSource]()
    var args: List[String] = ["-q", "-l7"]
    sources.append(s.command_line(args))
    sources.append(s.config(config))
    return s.resolve(sources)


def test_typed_batches_and_reuse() raises:
    var v = _values("level=4\nlevel=-1\nweight=1.5\n")
    var events = ArcPointer(List[Int]())

    def numbers(items: List[Int32], defaulted: Bool) {events}:
        events[].append(1000 + Int(defaulted))
        for item in items:
            events[].append(Int(item))

    def flag(items: List[Bool], defaulted: Bool) {events}:
        events[].append(2000 + Int(defaulted))
        events[].append(Int(items[0]))

    def weight(items: List[Float64], defaulted: Bool) {events}:
        events[].append(3000 + Int(defaulted))
        events[].append(Int(2 * items[0]))

    var levels = on_option("level", IntegerField[.int32, 16](), numbers)
    var jobs = on_option("jobs", IntegerField[.int32](), numbers)
    var quiet = on_option("quiet", BooleanField(), flag)
    var amount = on_option("weight", RealField(), weight)
    var missing = on_option("absent", IntegerField[.int32](), numbers)
    assert_equal(v.notify(), 0)
    assert_equal(OptionValues().notify(jobs), 0)
    assert_equal(v.notify(missing, quiet, levels, amount, jobs), 4)
    assert_equal(events[], [2000, 1, 1000, 7, 4, -1, 3000, 3, 1001, 2])
    events[].clear()
    assert_equal(v.notify(jobs, jobs), 2)
    assert_equal(events[], [1001, 2, 1001, 2])
    assert_equal(v.value("level", 2), "-1")


@fieldwise_init
struct Counting(FieldConverter, Movable):
    comptime Output = Int16
    var calls: ArcPointer[Int]

    def convert(self, data: ImmSpan[UInt8, _]) raises FieldError -> Int16:
        self.calls[] += 1
        return IntegerField[.int16]().convert(data)


def test_failure_at_each_position_and_no_delivery() raises:
    for bad in range(6):
        var input = String()
        for i in range(6):
            input += "level="
            input += "9x" if i == bad else "7"
            input += "\n"
        var v = _values(input)
        var calls = ArcPointer(0)
        var deliveries = ArcPointer(0)

        def receive(items: List[Int16], flag: Bool) {deliveries}:
            deliveries[] += len(items) + Int(flag)

        var jobs = on_option("jobs", Counting(calls), receive)
        var levels = on_option("level", Counting(calls), receive)
        with assert_raises(
            error=OptionError.notification(
                1, bad + 1, FieldError.trailing_bytes(1)
            )
        ):
            _ = v.notify(jobs, levels, jobs)
        assert_equal(deliveries[], 0)
        assert_equal(calls[], bad + 3)
        assert_equal(v.notify(jobs), 1)
        assert_equal(deliveries[], 2)
        assert_equal(calls[], bad + 4)


def test_mutable_callback_origin_and_known_absence() raises:
    var v = _values("")
    var total = 0

    def update(items: List[Int32], flag: Bool) {mut total}:
        total += Int(items[0]) + Int(flag)

    var bound = on_option("jobs", IntegerField[.int32](), update)
    assert_equal(v.notify(bound), 1)
    assert_equal(v.notify(bound), 1)
    _ = bound^
    assert_equal(total, 6)

    def fail(items: List[Float64], flag: Bool):
        abort("absent option invoked")

    assert_equal(v.notify(on_option("weight", RealField(), fail)), 0)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
