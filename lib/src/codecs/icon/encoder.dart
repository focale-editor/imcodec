import 'dart:math' as math;
import 'dart:typed_data';

import 'package:imcodec/src/encoder.dart';
import 'package:imcodec/src/image.dart';

/// Builds Windows ICO and Apple ICNS files from one image.
///
/// The image is reduced to every standard icon size it can fill, and never
/// enlarged. Icons are square, so any other shape is centred on a transparent
/// square.
abstract final class IconContainerEncoder {
  /// Square sizes stored in a Windows icon, in pixels.
  static const List<int> icoSizes = [16, 24, 32, 48, 64, 128, 256];

  /// Smallest Windows size stored as PNG; older readers expect bitmaps below.
  static const int _icoPngSize = 256;

  /// PNG records of an Apple icon and their size in pixels.
  ///
  /// The `ic11` to `ic14` records hold the Retina variants of smaller icons.
  static const List<(String type, int size)> _icnsPngRecords = [
    ('ic11', 32),
    ('ic12', 64),
    ('ic07', 128),
    ('ic13', 256),
    ('ic08', 256),
    ('ic14', 512),
    ('ic09', 512),
    ('ic10', 1024),
  ];

  /// Colour and mask records of the smallest Apple icons, which every system reads.
  static const List<(String color, String mask, int size)> _icnsBitmapRecords = [('is32', 's8mk', 16), ('il32', 'l8mk', 32)];

  /// Distinct pixel sizes, including the Retina representations.
  static final List<int> icnsSizes = List.unmodifiable(
    {for (final record in _icnsBitmapRecords) record.$3, for (final record in _icnsPngRecords) record.$2}.toList()..sort(),
  );

  /// Encodes straight RGBA [pixels] as a Windows icon.
  static Uint8List encodeIco(Uint8List pixels, int width, int height) {
    final Map<int, Uint8List> images = _reduce(pixels, width, height, icoSizes);
    final List<Uint8List> payloads = [
      for (final MapEntry(key: size, value: image) in images.entries)
        if (size < _icoPngSize) _bitmap(image, size) else _png(image, size),
    ];
    final ByteData header = ByteData(6 + 16 * images.length)
      ..setUint16(2, 1, Endian.little)
      ..setUint16(4, images.length, Endian.little);
    int offset = header.lengthInBytes;
    for (final (int index, int size) in images.keys.indexed) {
      final int entry = 6 + 16 * index;
      header
        // A zero byte stands for 256 pixels.
        ..setUint8(entry, size & 0xff)
        ..setUint8(entry + 1, size & 0xff)
        ..setUint16(entry + 4, 1, Endian.little)
        ..setUint16(entry + 6, 32, Endian.little)
        ..setUint32(entry + 8, payloads[index].length, Endian.little)
        ..setUint32(entry + 12, offset, Endian.little);
      offset += payloads[index].length;
    }
    final BytesBuilder output = BytesBuilder(copy: false)..add(header.buffer.asUint8List());
    payloads.forEach(output.add);
    return output.takeBytes();
  }

  /// Encodes straight RGBA [pixels] as an Apple icon.
  static Uint8List encodeIcns(Uint8List pixels, int width, int height) {
    final Map<int, Uint8List> images = _reduce(pixels, width, height, icnsSizes);
    final BytesBuilder records = BytesBuilder(copy: false);
    void add(String type, Uint8List data) {
      records
        ..add(type.codeUnits)
        ..add(_bigEndian(data.length + 8))
        ..add(data);
    }

    for (final (String color, String mask, int size) in _icnsBitmapRecords) {
      if (images[size] case final Uint8List image) {
        add(color, _packedChannels(image));
        add(mask, Uint8List.fromList([for (int offset = 3; offset < image.length; offset += 4) image[offset]]));
      }
    }
    final Map<int, Uint8List> encoded = {};
    for (final (String type, int size) in _icnsPngRecords) {
      if (images[size] case final Uint8List image) {
        add(type, encoded[size] ??= _png(image, size));
      }
    }
    final Uint8List body = records.takeBytes();
    return (BytesBuilder(copy: false)
          ..add('icns'.codeUnits)
          ..add(_bigEndian(body.length + 8))
          ..add(body))
        .takeBytes();
  }

  /// Encodes one square [image] of [size] pixels as PNG.
  static Uint8List _png(Uint8List image, int size) => encodePng(Image.fromRgba(width: size, height: size, bytes: image, copy: false));

  /// Encodes a 32-bit bitmap with the transparency mask icons append to it.
  static Uint8List _bitmap(Uint8List image, int size) {
    final int maskStride = (size + 31) ~/ 32 * 4;
    final ByteData data = ByteData(40 + size * size * 4 + maskStride * size)
      ..setUint32(0, 40, Endian.little)
      ..setInt32(4, size, Endian.little)
      // The declared height covers the colours and the mask.
      ..setInt32(8, size * 2, Endian.little)
      ..setUint16(12, 1, Endian.little)
      ..setUint16(14, 32, Endian.little)
      ..setUint32(20, size * size * 4 + maskStride * size, Endian.little);
    for (int y = 0; y < size; y++) {
      // Bitmap rows run from bottom to top.
      final int row = size - 1 - y;
      for (int x = 0; x < size; x++) {
        final int source = (y * size + x) * 4;
        final int target = 40 + (row * size + x) * 4;
        data
          ..setUint8(target, image[source + 2])
          ..setUint8(target + 1, image[source + 1])
          ..setUint8(target + 2, image[source])
          ..setUint8(target + 3, image[source + 3]);
        if (image[source + 3] == 0) {
          final int mask = 40 + size * size * 4 + row * maskStride + x ~/ 8;
          data.setUint8(mask, data.getUint8(mask) | 0x80 >> (x & 7));
        }
      }
    }
    return data.buffer.asUint8List();
  }

  /// Packs the red, green and blue planes with the icon run-length scheme.
  ///
  /// A control byte below 128 announces that many plus one literal bytes; any
  /// other repeats the next byte the control value minus 125 times.
  static Uint8List _packedChannels(Uint8List image) {
    final BytesBuilder output = BytesBuilder(copy: false);
    final int count = image.length ~/ 4;
    for (int channel = 0; channel < 3; channel++) {
      int value(int index) => image[index * 4 + channel];
      int runAt(int index) {
        int length = 1;
        while (length < 130 && index + length < count && value(index + length) == value(index)) {
          length++;
        }
        return length;
      }

      int index = 0;
      while (index < count) {
        final int run = runAt(index);
        if (run >= 3) {
          output
            ..addByte(run + 125)
            ..addByte(value(index));
          index += run;
          continue;
        }
        final int start = index;
        while (index < count && index - start < 128 && runAt(index) < 3) {
          index++;
        }
        output.addByte(index - start - 1);
        for (int literal = start; literal < index; literal++) {
          output.addByte(value(literal));
        }
      }
    }
    return output.takeBytes();
  }

  /// Four bytes of [value], most significant first.
  static Uint8List _bigEndian(int value) => Uint8List(4)..buffer.asByteData().setUint32(0, value);

  /// Reduces the image to each of the ascending [sizes] it fills.
  ///
  /// An image smaller than every size keeps the smallest one.
  static Map<int, Uint8List> _reduce(Uint8List pixels, int width, int height, List<int> sizes) {
    if (width <= 0 || height <= 0 || pixels.length != 4 * width * height) {
      throw ArgumentError('Invalid icon source dimensions');
    }
    final int side = math.max(width, height);
    final Map<int, Uint8List> images = {};
    // Later, smaller sizes read the largest reduction instead of the whole image.
    Uint8List source = pixels;
    int sourceWidth = width;
    int sourceHeight = height;
    for (final int size in sizes.reversed.where((size) => size <= side || size == sizes.first)) {
      final Uint8List image = _fit(source, sourceWidth, sourceHeight, size);
      if (images.isEmpty) {
        source = image;
        sourceWidth = sourceHeight = size;
      }
      images[size] = image;
    }
    return {for (final int size in sizes) size: ?images[size]};
  }

  /// Area-averages an image into a centred square of [size] pixels.
  ///
  /// Colours are weighted by their opacity, so transparent pixels never tint
  /// an edge.
  static Uint8List _fit(Uint8List pixels, int width, int height, int size) {
    final double step = math.max(1, math.max(width, height) / size);
    final int targetWidth = (width / step).round().clamp(1, size);
    final int targetHeight = (height / step).round().clamp(1, size);
    final int left = (size - targetWidth) ~/ 2;
    final int top = (size - targetHeight) ~/ 2;
    final List<_Interval> columns = _footprints(width, targetWidth);
    final List<_Interval> rows = _footprints(height, targetHeight);
    final Uint8List output = Uint8List(size * size * 4);
    for (int y = 0; y < targetHeight; y++) {
      for (int x = 0; x < targetWidth; x++) {
        double red = 0;
        double green = 0;
        double blue = 0;
        double alpha = 0;
        double total = 0;
        final _Interval ys = rows[y];
        final _Interval xs = columns[x];
        for (int row = ys.first; row < ys.end; row++) {
          final double vertical = ys.weight(row);
          for (int column = xs.first; column < xs.end; column++) {
            final double horizontal = xs.weight(column);
            final int offset = (row * width + column) * 4;
            final double weight = vertical * horizontal;
            final double opacity = weight * pixels[offset + 3];
            red += opacity * pixels[offset];
            green += opacity * pixels[offset + 1];
            blue += opacity * pixels[offset + 2];
            alpha += opacity;
            total += weight;
          }
        }
        if (alpha <= 0) {
          continue;
        }
        final int offset = ((top + y) * size + left + x) * 4;
        output[offset] = (red / alpha).round();
        output[offset + 1] = (green / alpha).round();
        output[offset + 2] = (blue / alpha).round();
        output[offset + 3] = (alpha / total).round();
      }
    }
    return output;
  }

  /// Maps each destination pixel to the span it covers in the source.
  static List<_Interval> _footprints(int source, int target) => [
    for (int index = 0; index < target; index++) _Interval(start: index * source / target, stop: (index + 1) * source / target),
  ];
}

/// A half-open source interval used by the area filter.
final class _Interval {
  /// Inclusive lower edge.
  final double start;

  /// Exclusive upper edge.
  final double stop;

  /// First contributing pixel.
  final int first;

  /// One beyond the last contributing pixel.
  final int end;

  /// Computes the integer loop bounds once per output row or column.
  _Interval({required this.start, required this.stop}) : first = start.floor(), end = stop.ceil();

  /// Fraction of a source pixel covered by the destination pixel.
  double weight(int pixel) => math.min(pixel + 1.0, stop) - math.max(pixel.toDouble(), start);
}
