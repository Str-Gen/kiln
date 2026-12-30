from datastructures import GrayView, NearestGray


def main() raises:
    var data: List[UInt8] = [10, 50, 90]
    var img = GrayView(Span(data), 3, 1)
    for x in [Float64(-0.5), 0.49, 0.5, 2.4]:
        var sample = NearestGray.sample(img, x, 0)
        if sample:
            print(x, sample.value())
        else:
            print(x, "outside")
