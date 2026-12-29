<p align="center">
  <img src="screenshots/overview.png" alt="Imcodec package illustration" width="180">
</p>

# Imcodec

Imcodec is a focused Flutter image codec for BMP, GIF, ICO, ICNS, JBIG2, JPEG, JPEG XL,
OpenEXR, PNG, QOI, TGA, TIFF, and WebP. It keeps a small straight-alpha RGBA image model and
exposes synchronous pure-Dart encoders and decoders, which makes expensive
conversions suitable for `Isolate.run`.

> [!NOTE]
> Animated GIF, JPEG XL, PNG, and WebP inputs currently return their first
> visible frame. Decoding preserves straight alpha and hidden RGB values where
> the source format carries them.

## Usage

```dart
import 'dart:isolate';
import 'dart:typed_data';

import 'package:imcodec/imcodec.dart' as img;

Future<Uint8List> exportWebP(
  Uint8List straightRgba,
  int width,
  int height,
) => Isolate.run(() {
  final img.Image image = img.Image.fromBytes(
    width: width,
    height: height,
    bytes: straightRgba.buffer,
    bytesOffset: straightRgba.offsetInBytes,
    numChannels: 4,
    order: img.ChannelOrder.rgba,
  );
  return img.encodeWebP(image);
});
```

The encoder entry points mirror the subset used by almost any image editor:

```dart
final Uint8List png = img.encodePng(image);
final Uint8List gif = img.encodeGif(
  image,
  options: const img.GifEncodeOptions(
    colorCount: 64,
    ditherAmount: 75,
  ),
); // one palette-indexed frame
final Uint8List jpeg = img.encodeJpg(
  image,
  options: const img.JpegEncodeOptions(quality: 90),
);
final Uint8List jpegXl = img.encodeJpegXl(image); // lossless Modular
final Uint8List quickJxl = img.encodeJpegXl(
  image,
  options: const img.JpegXlEncodeOptions(effort: img.JpegXlEffort.fast),
);
final Uint8List openExr = img.encodeOpenExr(image); // scene-linear half float
final Uint8List webp = img.encodeWebP(image); // lossless VP8L
final Uint8List lossyWebP = img.encodeWebP(
  image,
  options: const img.WebPEncodeOptions(quality: 82),
);
final Uint8List bmp = img.encodeBmp(image);
final Uint8List ico = img.encodeIco(image);
final Uint8List icns = img.encodeIcns(image);
final Uint8List tga = img.encodeTga(image); // RLE by default
final Uint8List qoi = img.encodeQoi(image);
final Uint8List tiff = img.encodeTiff(image); // PackBits by default
```

Decode supported data with format detection or a format-specific function:

```dart
final img.Image decoded = img.decodeImage(encodedBytes);
final img.Image png = img.decodePng(
  pngBytes,
  options: const img.PngDecodeOptions(maxPixels: 25_000_000),
);
```

Editors that must retain authored precision or process channels can use the
metadata-aware API. It keeps PNG/TIFF 16-bit samples, TIFF/OpenEXR float32
samples, CMYK JPEG/TIFF channels, CIELab and ICCLab TIFF channels, and embedded ICC
payloads without changing the small RGBA8 `Image` API used by existing callers. Lab
samples use the ICC encoding relative to D50: L* / 100, (a* + 128) / 255 and
(b* + 128) / 255; the RGBA8 view converts them to sRGB:

```dart
final img.DecodedImageMetadata? metadata = img.inspectImage(encodedBytes);
if (metadata?.requiresExactDecoding ?? false) {
  final img.DecodedImage decoded = img.decodeImageData(encodedBytes);
  // decoded.bytes contains straight RGB+A, CMYK+A or Lab+A samples in native depth.
}
```

Unsigned 16-bit and float32 samples in `DecodedImage.bytes` are little-endian.
`inspectImage` bounds ICC decompression through `maxIccProfileBytes`. It also
retains opaque EXIF, IPTC-IIM, and XMP packets where their container has a
standard representation: EXIF and XMP in PNG and WebP, EXIF/IPTC/XMP in JPEG,
and IPTC/XMP in TIFF. Each descriptive packet is copied into immutable bytes
and bounded independently through `maxDescriptiveMetadataBytes`.

To read the title, rating, camera or other fields, call
`metadata?.readPhotoMetadata()`. This uses [PhotoMetadata](https://pub.dev/packages/photometadata)
to merge standard and Extended XMP and read IPTC and EXIF fallbacks. It uses
the retained packets without scanning the file again. The semantic reader
accepts up to 4 MiB per packet. Raw packet access remains available.

OpenEXR decoding additionally bounds its floating-point output and expanded
scan-line working blocks through `maxDecodedBytes`. Applications with an
existing extended-sRGB float buffer can call `encodeOpenExrFloat32Rgba` to
retain values above display white.

## Desktop icons

`decodeIco` and `decodeIcns` select the largest supported representation.
`inspectImage` reports its dimensions without decoding its pixels. ICO accepts
embedded PNG and DIB bitmaps (including indexed colour, alpha and AND masks).
ICNS accepts PNG, compressed ARGB and classic RGB planes with opacity masks.
Unsupported records such as JPEG 2000 are skipped. A file with no supported
image raises `ImageCodecException`.

`encodeIco` and `encodeIcns` centre the artwork on transparent squares. They
include the standard sizes up to the source's longest dimension, capped at
256 and 1024 pixels respectively. Smaller artwork is padded to 16 pixels.
The same codecs are available via `ImageFormat.ico` and `ImageFormat.icns`.

## Spreading encoding across isolates

`encodeWith` is part of `RasterCodec` and `RasterEncoder`, so every codec
accepts a runner and `encodeImageWith` dispatches on format just like
`encodeImage`. Use `runSequentially` to run every task on the current isolate,
`onIsolates` to run one isolate per job, or `onBoundedIsolates` to cap the
number of concurrent isolates:

```dart
final Uint8List jpeg = await img.encodeJpgWith(
  img.onBoundedIsolates,
  image,
  options: const img.JpegEncodeOptions(quality: 90),
);
```

Both isolate runners also work in browsers, including WebAssembly builds,
where they execute tasks inline on the current thread. Applications can supply
a custom runner to move browser work to a Web Worker.

JPEG transforms MCU bands independently, JPEG XL spreads its modular groups
and context work, PNG filters row bands independently, and lossless WebP
selects and applies predictor-block bands independently. Lossy WebP currently
encodes inline. JPEG, PNG, and WebP keep small images inline because isolate
startup and byte transfer would cost more than the work saved. Their parallel
output is byte-for-byte identical to synchronous output.

BMP, GIF, TGA, and TIFF are dominated by inexpensive byte shuffling,
quantization, or run-length passes, while QOI carries state from every pixel to
the next. Measurements show that moving their buffers between isolates is
slower, so these formats accept a runner for API consistency but intentionally
encode inline.

`decodeImage` defaults to a 100-million-pixel allocation limit. Supply a typed
decode-options object to a format-specific helper when a lower limit is needed.

`maxPixels` alone no longer bounds memory once samples are kept natively: a
CMYK float32 pixel needs 20 bytes where an RGBA8 pixel needs 4. The
metadata-aware functions therefore also take `maxDecodedBytes`, which defaults
to the 400 MB an RGBA8 image at
`RasterDecodeOptions.defaultMaxPixels` would occupy, and is checked from
container metadata before any pixel buffer is allocated.

The format classes can also be used through `dart:convert`:

```dart
const img.PngCodec codec = img.PngCodec();
final Uint8List encoded = codec.encoder.convert(
  image,
  encodeOptions: const img.PngEncodeOptions(level: 7),
);
final img.Image decoded = codec.decode(
  encoded,
  decodeOptions: const img.PngDecodeOptions(maxPixels: 25_000_000),
);
```

Each `RasterCodec` composes an immutable `RasterEncoder` and `RasterDecoder`.
Compression and allocation choices are immutable per-operation options. The
shared `RasterDecodeOptions.defaultMaxPixels` value (100 million) is used
unless a lower limit is supplied to a decoding helper.

## Format behavior

A documentation on the behavior and implementation of formats in available in
[docs/formats.md](docs/formats.md).

The JPEG and WebP encoder implementations contain code derived from the MIT
licensed Dart `image` package.

The JPEG XL implementation is adapted from
[`koni_jxl`](https://github.com/zenbaku/koni_jxl), released by Jonathan Urzúa
under the MIT License. Its decoding logic includes work derived from the MIT
licensed [`JXLatte`](https://github.com/Traneptora/jxlatte) project.

---

Built for **[Focale](https://focale-editor.app)**, an advanced local image editor. Discover what these packages make possible in a real creative workflow.
