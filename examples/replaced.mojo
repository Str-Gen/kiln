from datastructures import replaced


def main():
    var readings: List[Int] = [2, -1, 8, -1, 13]
    var filled = replaced(readings, -1, 0)
    print(filled.collect())
