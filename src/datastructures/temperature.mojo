"""Absolute thermodynamic temperature, distinct from temperature differences."""
from .si_quantity import SI, UnitError, _finite, _result


struct AbsoluteTemperature(Comparable, ImplicitlyCopyable, Writable):
    """An owned, finite, nonnegative Kelvin reading.

    Arithmetic takes constant time and storage. Differences have a
    linear scale. Adding or subtracting a difference returns a new
    absolute value, subject to the same lower and upper limits.
    """

    var _kelvin: Float64

    def __init__(out self, kelvin: Float64) raises UnitError:
        """Require finite kelvins at or above absolute zero."""
        _finite(kelvin)
        if kelvin < 0:
            raise UnitError.below_absolute_zero
        self._kelvin = kelvin

    @staticmethod
    def from_celsius(celsius: Float64) raises UnitError -> Self:
        """Accept Celsius readings from −273.15 upward."""
        _finite(celsius)
        return Self(celsius + 273.15)

    @staticmethod
    def from_fahrenheit(fahrenheit: Float64) raises UnitError -> Self:
        """Accept Fahrenheit readings from −459.67 upward."""
        _finite(fahrenheit)
        return Self((fahrenheit + 459.67) * (5.0 / 9))

    def write_to(self, mut writer: Some[Writer]):
        """Append the Kelvin reading followed by its SI symbol."""
        writer.write(self._kelvin, " K")

    def kelvin(self) -> Float64:
        """Return the absolute reading in kelvins."""
        return self._kelvin

    def celsius(self) -> Float64:
        """Return the absolute reading in degrees Celsius."""
        return self._kelvin - 273.15

    def fahrenheit(self) raises UnitError -> Float64:
        """Return degrees Fahrenheit or raise if the result overflows."""
        return _result(self.celsius().fma(1.8, 32.0))

    def __eq__(self, other: Self) -> Bool:
        """Compare stored kelvins exactly."""
        return self._kelvin == other._kelvin

    def __lt__(self, other: Self) -> Bool:
        """Order temperatures by their stored kelvins."""
        return self._kelvin < other._kelvin

    def __sub__(self, other: Self) raises UnitError -> SI.TemperatureDelta:
        """Return the signed Kelvin difference between absolute readings."""
        return SI.TemperatureDelta(self._kelvin - other._kelvin)

    def __add__(self, delta: SI.TemperatureDelta) raises UnitError -> Self:
        """Move up by a signed difference, checking absolute zero and range."""
        return Self(_result(self._kelvin + delta.value()))

    def __sub__(self, delta: SI.TemperatureDelta) raises UnitError -> Self:
        """Move down by a signed difference, checking absolute zero and range.
        """
        return Self(_result(self._kelvin - delta.value()))
