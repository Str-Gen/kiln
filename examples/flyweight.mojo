from datastructures import FlyweightFactory


def main():
    var labels = FlyweightFactory[String]()
    var a = labels.intern("height")
    var b = labels.intern("height")
    print("same entry", a == b)
    print(b.value())
    print("distinct labels", len(labels))
