from datastructures import ObserverList, ODEObserver


@fieldwise_init
struct Column(ODEObserver):
    var index: Int

    def observe(mut self, time: Float64, state: List[Float64]) raises:
        print(time, state[self.index])


def main() raises:
    var observers = ObserverList[Column]()
    observers.append(Column(1))
    observers.append(Column(0))
    var point: List[Float64] = [4, 5]
    observers.observe(0.25, point)
