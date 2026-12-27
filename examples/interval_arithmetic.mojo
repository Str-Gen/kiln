from datastructures import RealInterval


def main():
    var distance = RealInterval(99, 101)
    var seconds = RealInterval(9.8, 10.2)
    var speed = distance / seconds
    print(speed.lower(), speed.upper())
    print((speed * seconds).contains(100))
