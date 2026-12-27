"""Price fields, mixed precision totals and extreme exponent gaps."""
from std.benchmark import keep
from std.testing import assert_equal
from datastructures import Decimal64
from timing import header, measure


def _run(n: Int) raises:
    var cents = List[Decimal64](capacity=n)
    var fine = List[Decimal64](capacity=n)
    var tiny = List[Decimal64](capacity=n)
    var text = List[String](capacity=n)
    for i in range(n):
        var c = (i * 93073 + 101) % 2000001 - 1000000
        cents.append(Decimal64(c, -2))
        fine.append(Decimal64(c * 131 + 51, -4))
        tiny.append(Decimal64(c, -89))
        text.append(String(cents[i]))
        assert_equal(Decimal64.parse(text[i]), cents[i])
    var reps = max(2, 8192 // n)
    var zero = Decimal64()

    def add(iteration: Int) {cents, fine, zero, n} -> Int:
        var sum = 0
        try:
            for i in range(n):
                var x = cents[i] + fine[i]
                keep(x)
                sum += Int(x < zero)
        except:
            return -1
        return sum

    def gap(iteration: Int) {cents, tiny, zero, n} -> Int:
        var sum = 0
        try:
            for i in range(n):
                var x = cents[i] + tiny[i]
                keep(x)
                sum += Int(x < zero)
        except:
            return -1
        return sum

    def parse(iteration: Int) {text, zero} -> Int:
        var sum = 0
        try:
            for s in text:
                var x = Decimal64.parse(s)
                keep(x)
                sum += Int(x < zero)
        except:
            return -1
        return sum

    def display(iteration: Int) {cents} -> Int:
        var sum = 0
        for x in cents:
            var s = String(x)
            keep(s)
            sum += len(s.as_bytes())
        return sum

    def round_prices(iteration: Int) {cents, zero} -> Int:
        var sum = 0
        try:
            for x in cents:
                var y = x.quantize(-1)
                keep(y)
                sum += Int(y < zero)
        except:
            return -1
        return sum

    measure("add", n, "native", reps, add)
    measure("gap", n, "native", reps, gap)
    measure("parse", n, "native", reps, parse)
    measure("print", n, "native", reps, display)
    measure("quantize", n, "native", reps, round_prices)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
