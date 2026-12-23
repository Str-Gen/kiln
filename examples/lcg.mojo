from datastructures import LinearCongruentialEngine


def main():
    var engine = LinearCongruentialEngine[48271, 0, 2147483647](1)
    print(engine.next_word())
    engine.discard(1)
    print(engine.next_word())
