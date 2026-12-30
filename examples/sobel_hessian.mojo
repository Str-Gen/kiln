from datastructures import GrayView, SobelGradient, SobelHessian


def main() raises:
    var pixels = List[UInt8]()
    for y in range(-3, 4):
        for x in range(-3, 4):
            pixels.append(UInt8(32 + x * x + 3 * y * y))
    var g = SobelGradient(GrayView(Span(pixels), 7, 7))
    var h = SobelHessian(g)
    print("center curvature", h.dxx()[24], h.dxy()[24], h.dyy()[24])
