"""Object identities independent of key equality."""

from std.memory import Pointer
from std.testing import assert_equal
from datastructures import PointerKey, PointerHashSet
from lifetime_probe import LifetimeProbe


struct ByParity(PointerKey):
    comptime Element = LifetimeProbe
    comptime Key = Int

    @staticmethod
    def key(value: LifetimeProbe) -> Int:
        return value.id % 2


@fieldwise_init
struct Record(Movable):
    var code: Int
    var serial: Int


struct ByCode(PointerKey):
    comptime Element = Record
    comptime Key = Int

    @staticmethod
    def key(value: Record) -> Int:
        return value.code


@fieldwise_init
struct Saved(ImplicitlyCopyable):
    var serial: Int
    var address: Int


def check_records(
    table: PointerHashSet[ByCode, _, _], model: Dict[Int, Saved]
) raises:
    assert_equal(len(table), len(model))
    for k in model:
        assert_equal(table[k].serial, model[k].serial)
        assert_equal(Int(Pointer(to=table[k])), model[k].address)
