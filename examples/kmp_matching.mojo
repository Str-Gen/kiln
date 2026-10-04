from datastructures import KMPPattern, KMPStringPattern


def main():
    var pattern = KMPStringPattern("ana")
    print("banana:", pattern.find_all("banana"))
    print("ananas:", pattern.find_all("ananas"))
    var sequence: List[Int] = [1, 2, 1, 2, 1]
    var needle: List[Int] = [1, 2, 1]
    var compiled = KMPPattern[Int](needle)
    print("sequence:", compiled.find_all(sequence))
    print("empty:", KMPStringPattern("").find_all("ab"))
