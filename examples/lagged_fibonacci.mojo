from datastructures import LaggedFibonacciEngine


def main():
    var engine = LaggedFibonacciEngine[48, 607, 273]()
    print(engine.next_word())
    print(engine.next_word())
