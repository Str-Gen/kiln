from datastructures import ManyToOne


def main() raises:
    var teams = ManyToOne[String, Int]()
    _ = teams.insert("Ada", 2)
    _ = teams.insert("Max", 2)
    print(teams.lefts(2))
    print(teams.replace("Ada", "Max", 1))
