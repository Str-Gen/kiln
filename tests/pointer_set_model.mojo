"""Object identities independent of key equality."""

from datastructures import PointerKey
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
