from datastructures import GrayView, EdgeMode, SobelGradient, harris_response


def main() raises:
    var pixels = List[UInt8]()
    for y in range(13):
        for x in range(13):
            pixels.append(UInt8(255 if x >= 6 and y >= 6 else 0))
    var g = SobelGradient(GrayView(Span(pixels), 13, 13), edge=EdgeMode.clamp)
    var scores = harris_response(g)
    print("corner", scores[6 * 13 + 6], "edge", scores[6 * 13 + 10])
