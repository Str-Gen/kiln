"""SI arithmetic and conversion over measurements with varied magnitudes."""
from std.memory import bitcast
from datastructures import SI, ScaledUnit, AbsoluteTemperature
from value_timing import header, measure


def _run(n: Int) raises:
    var inputs = List[Float64](capacity=n)
    var seed = UInt64(20261227)
    for _ in range(n):
        seed = seed * UInt64(6364136223846793005) + UInt64(1442695040888963407)
        inputs.append(Float64(1 + seed % UInt64(100000)) / 64)
    var km = ScaledUnit[SI.Length](1000)
    var cm = ScaledUnit[SI.Length](0.01)

    def arithmetic() raises {inputs} -> UInt64:
        var total = UInt64(0)
        for x in inputs:
            var y = (SI.Length(x) + SI.Length(3)) * 2.5
            total += bitcast[.uint64](y.value())
        return total

    def derived() raises {inputs} -> UInt64:
        var total = UInt64(0)
        for x in inputs:
            var force: SI.Force = (
                SI.Mass(2.5) * SI.Length(x) / SI.Time(x + 1).power[2]()
            )
            total += bitcast[.uint64](force.value())
        return total

    def scale() raises {inputs, km, cm} -> UInt64:
        var total = UInt64(0)
        for x in inputs:
            total += bitcast[.uint64](km.convert(x, cm))
        return total

    def heat() raises {inputs} -> UInt64:
        var total = UInt64(0)
        for x in inputs:
            var t = AbsoluteTemperature.from_celsius(x)
            var adjusted = t + SI.TemperatureDelta(10)
            total += bitcast[.uint64](adjusted.kelvin())
        return total

    def direct() raises {inputs, km} -> UInt64:
        var total = UInt64(0)
        for x in inputs:
            total += bitcast[.uint64](km.quantity(x).value())
        return total

    for j in range(-2, 7):
        measure(0, n, 1, j, arithmetic)
        measure(1, n, 1, j, derived)
        measure(2, n, 1, j, scale)
        measure(3, n, 1, j, heat)
        measure(4, n, 1, j, direct)


def main() raises:
    header()
    for n in [7, 257, 4099]:
        _run(n)
