from datastructures import GrayView, BilinearGray


def main() raises:
    var data: List[UInt8] = [0, 255, 255, 0]
    var image = GrayView(Span(data), 2, 2)
    var value = BilinearGray.sample(image, 0.5, 0.5).value()
    print("center", value, "rounded", BilinearGray.byte(value))
