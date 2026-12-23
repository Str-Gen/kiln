from datastructures import DeVector


def main() raises:
    var stops = DeVector[String]()
    stops.reserve(8)
    stops.append("Central")
    stops.appendleft("Harbor")
    print(stops[0], stops[1])
    _ = stops.pop()
    print(stops.popleft(), len(stops))
