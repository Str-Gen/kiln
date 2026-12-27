from datastructures import SI


def main() raises:
    var lap = SI.Length(400)
    var run = lap * 4 + SI.Length(9.344)
    print("distance in metres", run.value())
    print("halfway", (run / 2).value())
