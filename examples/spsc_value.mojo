from datastructures import spsc_value


def main():
    var publisher, reader = spsc_value[Int]()
    publisher.publish(12)
    publisher.publish(14)
    print(reader.take().value())
    print(Bool(reader.take()))
