from datastructures import WallTimer


def main() raises:
    var timer = WallTimer(0)
    timer.stop(15)
    timer.resume(100)
    print(timer.elapsed(112))
