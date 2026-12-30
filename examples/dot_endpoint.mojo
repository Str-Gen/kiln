from datastructures import read_dot_endpoint


def main() raises:
    var e = read_dot_endpoint('"unit:1":out:ne')
    print(e.name, e.port.value().name, e.port.value().compass.value())
