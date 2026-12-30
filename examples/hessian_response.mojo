from datastructures import (
    GrayView,
    SobelGradient,
    SobelHessian,
    hessian_response,
)


def main() raises:
    var pixels = List[UInt8]()
    for y in range(-4, 5):
        for x in range(-4, 5):
            pixels.append(UInt8(40 + x * x - y * y))
    var h = SobelHessian(SobelGradient(GrayView(Span(pixels), 9, 9)))
    var values = hessian_response[4](h, 2)
    print("saddle determinant", values[40])
