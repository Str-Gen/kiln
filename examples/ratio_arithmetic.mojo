from datastructures import StaticRatio


def main():
    var second = StaticRatio[1]()
    var frame = StaticRatio[1001, 30000]()
    print(second / frame, " frames/s")
    print(frame + frame, " seconds")
