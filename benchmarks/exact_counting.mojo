"""Exact result construction with bit-length checksums and no decimal output."""

from std.benchmark import keep
from std.math import comb, factorial, perm
from datastructures import (
    BigInt,
    big_factorial,
    binomial_coefficient,
    double_factorial,
    falling_factorial,
    fibonacci,
    fibonacci_pair,
    rising_factorial,
)
from timing import header, measure


def _consume(x: BigInt) -> Int:
    keep(x)
    return x.sign() * x.bit_length()


def _case(n: Int) raises:
    var k = n // 2

    def plain(rep: Int) {n} -> Int:
        var x = BigInt(1)
        for i in range(2, n + 1):
            x = x * BigInt(i)
        return _consume(x)

    def balanced(rep: Int) {n} -> Int:
        try:
            var x = big_factorial(n)
            return _consume(x)
        except:
            return 0

    def parity(rep: Int) {n} -> Int:
        try:
            var x = double_factorial(n)
            return _consume(x)
        except:
            return 0

    def positive(rep: Int) {n, k} -> Int:
        try:
            var x = falling_factorial(n, k)
            return _consume(x)
        except:
            return 0

    def negative(rep: Int) {n, k} -> Int:
        try:
            var x = rising_factorial(-n, k)
            return _consume(x)
        except:
            return 0

    def central(rep: Int) {n, k} -> Int:
        try:
            var x = binomial_coefficient(n, k)
            return _consume(x)
        except:
            return 0

    def sparse(rep: Int) {n} -> Int:
        try:
            var x = binomial_coefficient(n, 5)
            return _consume(x)
        except:
            return 0

    var f = big_factorial(n)
    if (
        f != double_factorial(n) * double_factorial(n - 1)
        or f != falling_factorial(n, k) * big_factorial(n - k)
        or f
        != binomial_coefficient(n, k) * big_factorial(k) * big_factorial(n - k)
        or rising_factorial(-n, k).magnitude() != falling_factorial(n, k)
    ):
        raise Error("counting preflight failed")
    var reps = max(1, 4096 // n)
    # Convert the pinned machine result to the same owned output.
    if n <= 20:

        def small_factorial(rep: Int) {n} -> Int:
            return _consume(BigInt(factorial(n)))

        def small_falling(rep: Int) {n, k} -> Int:
            return _consume(BigInt(perm(n, k)))

        def reflected(rep: Int) {n, k} -> Int:
            var x = perm(n, k)
            return _consume(BigInt(-x if k % 2 else x))

        measure("factorial", n, "stdlib", reps, small_factorial)
        measure("falling", n, "stdlib", reps, small_falling)
        measure("rising", n, "stdlib", reps, reflected)
    if n <= 66:

        def small_central(rep: Int) {n, k} -> Int:
            return _consume(BigInt(comb(n, k)))

        def small_sparse(rep: Int) {n} -> Int:
            return _consume(BigInt(comb(n, 5)))

        measure("central", n, "stdlib", reps, small_central)
        measure("choose5", n, "stdlib", 1024, small_sparse)
    measure("factorial", n, "plain", reps, plain)
    measure("factorial", n, "tree", reps, balanced)
    measure("double", n, "tree", reps, parity)
    measure("falling", n, "tree", reps, positive)
    measure("rising", n, "tree", reps, negative)
    measure("central", n, "scalar", reps, central)
    measure("choose5", n, "scalar", 1024, sparse)


def _fib(n: Int) raises:
    def single(rep: Int) {n} -> Int:
        try:
            var x = fibonacci(n)
            return _consume(x)
        except:
            return 0

    def pair(rep: Int) {n} -> Int:
        try:
            var a, b = fibonacci_pair(n)
            return _consume(a) + _consume(b)
        except:
            return 0

    var a, b = fibonacci_pair(n)
    if a != fibonacci(n) or b != fibonacci(n + 1):
        raise Error("Fibonacci preflight failed")
    var reps = max(1, 65536 // n)
    measure("fibonacci", n, "single", reps, single)
    measure("successors", n, "pair", reps, pair)


def main() raises:
    header()
    for n in [7, 20, 33, 127, 513, 2049, 4097]:
        _case(n)
    for n in [33, 93, 257, 4097, 16385, 65537]:
        _fib(n)
