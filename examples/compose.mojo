from datastructures import compose


def scale(var x: Int) -> Int:
    return x * 3


def label(var x: Int) -> String:
    return String("score ") + String(x)


def main():
    var score = compose(label, scale)
    print(score(7))
