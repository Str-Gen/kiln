from std.memory import ArcPointer
from std.testing import TestSuite, assert_true, assert_equal, assert_raises
from datastructures import ObserverList, ODEObserver, Dopri5, integrate_times


@fieldwise_init
struct Collector(ODEObserver):
    var id: Int
    var fail: Bool
    var events: ArcPointer[List[Int]]

    def observe(mut self, time: Float64, state: List[Float64]) raises:
        self.events[].append(100 * self.id + Int(time * 10) + Int(state[0]))
        if self.fail:
            raise Error("observer stopped")


def test_order_and_early_failure() raises:
    var log = ArcPointer(List[Int]())
    var observers = ObserverList[Collector]()
    var state: List[Float64] = [4]
    observers.observe(0, state)
    assert_equal(observers.completed(), 0)
    for i in range(5):
        observers.append(Collector(i, i == 2, log))
    with assert_raises(contains="observer stopped"):
        observers.observe(0.5, state)
    var expected = [9, 109, 209]
    assert_equal(log[], expected)
    assert_equal(len(observers), 5)
    assert_equal(observers.completed(), 2)
    assert_equal(observers[2].id, 2)


def test_nested_lists_in_driver() raises:
    var log = ArcPointer(List[Int]())
    var observers = ObserverList[ObserverList[Collector]]()
    for i in range(2):
        var group = ObserverList[Collector]()
        for j in range(2):
            group.append(Collector(i * 2 + j, False, log))
        observers.append(group^)

    def watch(t: Float64, y: List[Float64]) raises {mut observers}:
        observers.observe(t, y)

    def zero(t: Float64, v: List[Float64], mut dy: List[Float64]):
        dy[0] = 0

    var initial: List[Float64] = [3]
    var a = Dopri5(0, initial)
    var times: List[Float64] = [0, 0.5, 1]
    _ = integrate_times(a, zero, watch, times, 1)
    var expected = [3, 103, 203, 303, 8, 108, 208, 308, 13, 113, 213, 313]
    assert_equal(log[], expected)
    assert_equal(observers.completed(), 2)
    assert_equal(observers[1].completed(), 2)


def main() raises:
    TestSuite.discover_tests[__functions_in_module()]().run()
