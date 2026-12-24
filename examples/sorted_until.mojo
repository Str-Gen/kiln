"""Find the first repeated or out-of-order key."""
from datastructures import sorted_until


def main():
    var a: List[Int32] = [1, 2, 3, 4, 4, 7, 6]
    print(sorted_until[width=4](a), sorted_until[width=4, strict=True](a))
    var words: List[String] = ["sun", "sky", "it", "go", "owl"]
    print(sorted_until(words, lambda x, y: x.byte_length() > y.byte_length()))
