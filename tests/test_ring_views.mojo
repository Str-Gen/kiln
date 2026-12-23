from std.testing import (
    TestSuite,
    assert_equal,
    assert_raises,
    assert_true,
    assert_false,
)
from datastructures import CircularBuffer
from std.collections.deque import Deque
from lifetime_probe import LifetimeProbe
from std.memory import ArcPointer


def test_views() raises:
    for c in [0, 1, 2, 7, 32]:
        var b = CircularBuffer[String](c)
        var q = Deque[String]()
        for i in range(500):
            var x = String(i)
            if i % 5:
                _ = b.append(x.copy())
                q.append(x.copy())
                if len(q) > c:
                    _ = q.popleft()
            else:
                _ = b.appendleft(x.copy())
                q.appendleft(x.copy())
                if len(q) > c:
                    _ = q.pop()
            var a, z = b.chunks()
            assert_equal(len(a) + len(z), len(q))
            for j in range(len(q)):
                assert_equal(a[j] if j < len(a) else z[j - len(a)], q[j])
            if i % 11 == 0:
                b.linearize()
                b.linearize()
                var u, v = b.chunks()
                assert_equal(len(v), 0)
                assert_equal(len(u), len(q))
                for j in range(len(q)):
                    assert_equal(u[j], q[j])


def test_owned() raises:
    var d = ArcPointer(List[Int](length=12, fill=0))
    var m = ArcPointer(0)
    var b = CircularBuffer[LifetimeProbe](7)
    for i in range(12):
        _ = b.append(LifetimeProbe(i, d, m))
    b.linearize()
    for i in range(7):
        assert_equal(b[i].id, i + 5)
    b.clear()
    for i in range(12):
        assert_equal(d[][i], 1)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
