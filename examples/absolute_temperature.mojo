from datastructures import SI, ScaledUnit, AbsoluteTemperature


def main() raises:
    var start = AbsoluteTemperature.from_celsius(20)
    var delta_f = ScaledUnit[SI.TemperatureDelta](5.0 / 9)
    var next = start + delta_f.quantity(18)
    print("final Celsius", next.celsius())
    print("rise in kelvins", (next - start).value())
    print("final Fahrenheit", next.fahrenheit())
