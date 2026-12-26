# Eight-bit color images

Use a [ColorView](../examples/color_view.mojo) to borrow interleaved
bytes. Coordinates count pixels. Row strides and offsets count bytes.

```mojo
var view = ColorView(
    Span(storage), columns, rows, order=PixelOrder.bgra,
    stride=-pitch, offset=(rows - 1) * pitch,
)
var region = view.window(left, top, width, height)
var gray = rgb_to_gray(region)
```

Here `rows` is positive and `pitch` includes row padding. A negative
stride puts the last stored row at logical y = 0. With no stride or
offset, the first row starts at byte zero and rows are packed. The
default order is `PixelOrder.rgb`. Other orders are `bgr`, `rgba` and
`bgra`. Alpha is straight, with 255 opaque.

## Borrowing and bounds

`ColorView` reuses [GrayView](raster.md) over the active bytes.
A view, its copies, its `row(y)` spans and the result of
`window(x, y, width, height)` all alias the original storage. Keep
that storage alive without resizing. A row excludes padding and
presents channels in storage order. Only mutable input allows
`set_pixel` or a write through a row. A pixel read `view[x, y]`
returns a detached `RGBA8` in semantic red, green, blue, alpha
order, supplying 255 when absent. A write stores the available
channels directly and ignores alpha in a three-channel target.

Check nonnegative dimensions and the byte width first, including on
zero-height images. Apply the raster checks on offset, extent and
disjoint rows. Each window must fit both axes. Out-of-bounds pixel
writes raise `RasterError.out_of_bounds` before any store.
Construction, views, access and mutation cost O(1) time and space.

## Conversion rules

All outputs own packed `List[UInt8]` storage in logical row order.
For N pixels each operation uses O(N+1) time and output space plus
O(width) temporary values. Empty images return empty lists without
walking rows. Size checks precede allocation.

| Operation | Meaning |
|---|---|
| [`split_rgb(image)`](../examples/rgb_planes.mojo) | Return three separate planes in red, green, blue order. Ignore alpha and retain raw color. |
| `interleave_rgb(red, green, blue, order=...)` | Read three independently strided gray views. Reject unequal dimensions with `RasterError.invalid_shape`. Supply opaque alpha when needed. |
| [`convert_color(image, order)`](../examples/color_convert.mojo) | Reorder, copy, add opaque alpha or composite onto black when removing alpha. |
| [`rgb_to_gray(image)`](../examples/rgb_gray.mojo) | Composite onto black when applicable, then compute a gray byte. |
| `gray_to_rgb(image)` | Repeat each gray byte three times. |

Compositing a channel c uses `(c * alpha + 127) // 255`. The gray
value is `(4915*r + 9667*g + 1802*b + 8192) >> 14`. These integer
rules match the selected Boost.GIL conversions. They operate on
stored bytes without a transfer function or color profile.

The optional compile-time width is 1, 2, 4, 8 or 16 pixels.
The default follows the target's `UInt32` SIMD width up to 16.
Use `rgb_to_gray[1](image)` for scalar work. Complete groups stay
inside active rows. The last partial group uses individual pixels.
See [byte comparisons and timing](f-series/review-wave21.md).
