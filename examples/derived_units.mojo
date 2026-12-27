from datastructures import SI, SIQuantity


def main() raises:
    var dt = SI.Time(2)
    var accel: SI.Acceleration = SI.Length(8) / dt.power[2]()
    var force: SI.Force = SI.Mass(5) * accel
    var energy: SIQuantity[2, 1, -2] = force * SI.Length(3)
    print("joules", energy.value())
    print("newtons", force.value())
    print("metres", SI.Area(49).root[2]().value())
