"""Check replacement commits and preservation with independent event lists."""

from std.memory import ArcPointer
from std.testing import TestSuite, assert_equal, assert_raises
from std.traits.deinitable import deinit
from datastructures import ResourcePolicy, ResourceError, UniqueResource
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct Audit(ResourcePolicy):
    comptime Resource = Int
    var log: ArcPointer[List[Int]]

    def valid(self, value: Int) -> Bool:
        self.log[].append(2 * value)
        return value >= 0

    def release(mut self, var value: Int):
        self.log[].append(2 * value + 1)


def test_sequences() raises:
    for code in range(625):
        var log = ArcPointer(List[Int]())
        var owner = UniqueResource(Audit(log), -1)
        var expect: List[Int] = [-2]
        var current = -1
        var rest = code
        for i in range(4):
            var cmd = rest % 5
            rest //= 5
            if cmd == 0:
                owner.reset()
                if current >= 0:
                    expect.append(2 * current + 1)
                current = -1
            elif cmd == 1:
                var got = owner.release()
                assert_equal(got.value() if got else -1, current)
                current = -1
            else:
                var pending = Optional[Int]()
                if cmd != 2:
                    var value = -i - 2 if cmd == 3 else i
                    pending = value
                    expect.append(2 * value)
                if cmd == 4:
                    if current >= 0:
                        expect.append(2 * current + 1)
                    current = i
                assert_equal(owner.try_reset(pending), cmd == 4)
                assert_equal(Bool(pending), cmd == 3)
                if pending:
                    assert_equal(pending.value(), -i - 2)
            assert_equal(log[], expect)
            assert_equal(Bool(owner), current >= 0)
            if current >= 0:
                assert_equal(owner.get(), current)
            else:
                with assert_raises(error=ResourceError.empty):
                    _ = owner.get()
        var moved = owner^
        deinit(moved^)
        if current >= 0:
            expect.append(2 * current + 1)
        assert_equal(log[], expect)


@fieldwise_init
struct Pool(ResourcePolicy):
    comptime Resource = LifetimeProbe
    var released: ArcPointer[List[Int]]

    def valid(self, item: LifetimeProbe) -> Bool:
        return item.id != 1

    def release(mut self, var item: LifetimeProbe):
        self.released[].append(item.id)


def test_rejection_does_not_move() raises:
    var drops = ArcPointer(List[Int](length=3, fill=0))
    var moves = ArcPointer(0)
    var released = ArcPointer(List[Int]())
    var owner = UniqueResource(Pool(released), LifetimeProbe(0, drops, moves))
    var invalid = Optional(LifetimeProbe(1, drops, moves))
    var before = moves[]
    assert_equal(owner.try_reset(invalid), False)
    assert_equal(moves[], before)
    assert_equal(owner.get().id, 0)
    assert_equal(invalid.value().id, 1)
    assert_equal(drops[], [0, 0, 0])
    deinit(invalid^)
    var candidate = Optional(LifetimeProbe(2, drops, moves))
    assert_equal(owner.try_reset(candidate), True)
    assert_equal(Bool(candidate), False)
    assert_equal(released[], [0])
    assert_equal(drops[], [1, 1, 0])
    var rest = owner.release()
    deinit(owner^)
    assert_equal(rest.value().id, 2)
    deinit(rest^)
    assert_equal(drops[], [1, 1, 1])
    assert_equal(released[], [0])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
