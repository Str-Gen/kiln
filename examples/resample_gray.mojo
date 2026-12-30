from datastructures import GrayView, ImageAffine, NearestGray, resample_gray


def main() raises:
    var data: List[UInt8] = [1, 2, 3, 4, 5, 6]
    var view = GrayView(Span(data), 3, 2)
    var dst_to_src = ImageAffine(0, -1, 1, 0, 0, 1)
    var rotated = resample_gray[NearestGray, 4](view, dst_to_src, 2, 3)
    print("clockwise", rotated)
