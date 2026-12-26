"""One reverse sweep over a shared subexpression."""
from datastructures import GradientTape


def main() raises:
    var tape = GradientTape[1]()
    var x = tape.variable(3.0)
    var y = tape.variable(2.0)
    var product = tape.mul(x, y)
    var square = tape.mul(product, product)
    var z = tape.add(square, product)
    var grad = tape.gradient(z)
    print(tape.value(z), grad[x], grad[y])
    var targets: List[Int] = [square, product]
    var weights: List[Float64] = [0.5, -1]
    var combined = tape.vjp(targets, weights)
    print(combined[x], combined[y])
