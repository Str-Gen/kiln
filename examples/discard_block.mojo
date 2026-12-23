from datastructures import DiscardBlockEngine, MT19937


def main():
    var engine = DiscardBlockEngine[MT19937, 7, 3](MT19937())
    for _ in range(6):
        print(engine.next_word())
