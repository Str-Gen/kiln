from datastructures import GrayView, SobelGradient, EdgeMode


def main() raises:
    var data: List[UInt8] = [0, 0, 255, 0, 0, 255, 0, 0, 255]
    var gradient = SobelGradient[4](
        GrayView(Span(data), 3, 3), edge=EdgeMode.clamp
    )
    print(
        "horizontal and vertical contrast", gradient.dx()[4], gradient.dy()[4]
    )
