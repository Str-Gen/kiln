from datastructures import FlyweightFactory


def main():
    var cache = FlyweightFactory[String, True]()
    var handle = cache.intern("temporary")
    print(handle.value())
    _ = handle^
    print("live entries", len(cache))
    print("expired entries removed", cache.collect())
