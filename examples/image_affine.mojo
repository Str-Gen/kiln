from datastructures import ImageAffine


def main() raises:
    var transform = ImageAffine.scale(2, 4).then(ImageAffine.translation(-1, 5))
    var x, y = transform.map(6, 7)
    var u, v = transform.inverse().map(x, y)
    print("image", x, y, "source", u, v)
