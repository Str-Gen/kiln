from datastructures import flow, transformed


def main():
    var x: List[Int] = [-3, 1, 7]
    var f = flow(lambda (v: Int) -> Int: v * v, lambda (v: Int) -> Int: v + 2)
    for result in transformed(x, f^):
        print(result)
