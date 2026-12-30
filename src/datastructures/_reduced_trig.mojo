"""Shared small-angle series for CPU sphere kernels."""


def _inverse_factorial(n: Int) -> Float64:
    # Called only at compile time for n <= 17, with exact integer products.
    var product = 1
    for i in range(2, n + 1):
        product *= i
    return 1 / Float64(product)


@inline(.always)
def _reduced_trig[
    width: Int, //
](x: SIMD[.float64, width]) -> Tuple[
    SIMD[.float64, width], SIMD[.float64, width]
]:
    """Cosine, sine for radians with |x| <= pi/4, after range reduction."""
    var z = -(x * x)
    # Taylor series through x^17 and x^16 on [-pi/4, pi/4]. Use
    # separate operations so targets without FMA keep SIMD arithmetic.
    comptime top_sin = _inverse_factorial(17)
    comptime top_cos = _inverse_factorial(16)
    var s = SIMD[.float64, width](top_sin)
    var c = SIMD[.float64, width](top_cos)
    comptime for j in range(8):
        comptime k = 2 * (7 - j)
        comptime odd = _inverse_factorial(k + 1)
        comptime even = _inverse_factorial(k)
        s = s * z + odd
        c = c * z + even
    s *= x
    return c, s
