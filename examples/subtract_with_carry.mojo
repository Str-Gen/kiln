from datastructures import SubtractWithCarryEngine


def main():
    var engine = SubtractWithCarryEngine[24, 24, 10]()
    print(engine.next_word())
    print(engine.next_word())
