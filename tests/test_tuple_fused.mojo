"""Check the fused signature as a first-class, reusable unary callable."""
from std.memory import ArcPointer, OwnedPointer
from std.testing import TestSuite, assert_equal, assert_raises
from datastructures import bind_front, fused, unpack
from lifetime_probe import LifetimeProbe


@fieldwise_init
struct Reader(Movable, def(LifetimeProbe, Int) raises -> OwnedPointer[Int]):
    var key: LifetimeProbe

    def __call__(
        self, value: LifetimeProbe, extra: Int
    ) raises -> OwnedPointer[Int]:
        if extra < 0:
            raise Error("negative input")
        return OwnedPointer(17 * self.key.id + value.id + extra)


def _consume(
    f: Some[def(Tuple[LifetimeProbe, Int]) raises -> OwnedPointer[Int]],
    row: Tuple[LifetimeProbe, Int],
) raises -> Int:
    var value = f(row)
    return value[]


def test_move_only() raises:
    var drops = ArcPointer(List[Int](length=2, fill=0))
    var moves = ArcPointer(0)
    var f = fused(Reader(LifetimeProbe(1, drops, moves)))
    var row = (LifetimeProbe(0, drops, moves), Int(-1))
    var base = moves[]
    with assert_raises(contains="negative input"):
        _ = f(row)
    row[1] = 4
    assert_equal(_consume(f, row), 21)
    assert_equal(moves[], base)
    var other = f^
    assert_equal(_consume(other, row), 21)
    _ = other^
    assert_equal(drops[], [0, 1])
    _ = row^
    assert_equal(drops[], [1, 1])


def _score(a: Int, b: OwnedPointer[Int], c: Bool) -> Int:
    return a * 65537 + b[] * 3 + Int(c)


def test_composition() raises:
    var reader = fused(_score)
    for i in range(1024):
        var a = i % 31
        var b = 17 * i % 257
        var c = Bool(i % 2)
        var row = (a, OwnedPointer(b), c)
        var expected = _score(a, row[1], c)
        assert_equal(reader(row), expected)
        assert_equal(reader(row), unpack(_score, row))
        var prepared = fused(bind_front(_score, (a, OwnedPointer(b))))
        assert_equal(prepared((c,)), expected)
        assert_equal(prepared((not c,)), _score(a, row[1], not c))
        assert_equal(row[1][], b)


def test_empty() raises:
    var effects = List[Int]()

    def hit() {mut effects}:
        effects.append(len(effects))

    var f = fused(hit)
    assert_equal(len(effects), 0)
    f(Tuple[]())
    f(Tuple[]())
    assert_equal(effects, [0, 1])


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
