from datastructures import MT19937


def main():
    var engine = MT19937()
    print(engine.next_word())
    print(engine.next_word())
