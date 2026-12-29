import 'dart:typed_data';

import 'package:imcodec/src/codecs/bmp.dart';
import 'package:imcodec/src/codecs/exception.dart';
import 'package:imcodec/src/codecs/png.dart';
import 'package:imcodec/src/formats/image_format.dart';
import 'package:imcodec/src/image.dart';

/// Selected representation of an ICO or ICNS container, before pixel allocation.
final class IconFrame {
  /// Width of the embedded image.
  final int width;

  /// Height of the embedded image.
  final int height;

  /// Only the selected payload is decoded.
  final Uint8List _bytes;

  /// PNG, Windows bitmap, Apple colour planes or Apple alpha-first planes.
  final _Storage _storage;

  /// Separate opacity plane of an older Apple representation.
  final Uint8List? _mask;

  /// Retains bounded views into the original file.
  const IconFrame._({required this.width, required this.height, required this._bytes, required this._storage, this._mask});

  /// Whether this is an icon directory, excluding Windows cursors.
  static bool isIco(Uint8List bytes) => bytes.length >= 6 && ByteData.sublistView(bytes).getUint32(0) == 0x00000100;

  /// Whether the container starts with the Apple icon signature.
  static bool isIcns(Uint8List bytes) => bytes.length >= 4 && ByteData.sublistView(bytes).getUint32(0) == 0x69636e73;

  /// Finds the highest-resolution supported Windows entry, preferring full colour.
  static IconFrame ico(Uint8List bytes) {
    if (!isIco(bytes)) {
      throw const ImageCodecException('Expected an ICO file');
    }
    final ByteData data = ByteData.sublistView(bytes);
    final int count = data.getUint16(4, Endian.little);
    final int directoryEnd = 6 + 16 * count;
    if (count == 0 || directoryEnd > bytes.length) {
      throw const ImageCodecException('Invalid ICO directory');
    }
    IconFrame? best;
    int bestRank = 0;
    for (int index = 0; index < count; index++) {
      final int entry = 6 + 16 * index;
      final int width = bytes[entry] == 0 ? 256 : bytes[entry];
      final int height = bytes[entry + 1] == 0 ? 256 : bytes[entry + 1];
      final int length = data.getUint32(entry + 8, Endian.little);
      final int offset = data.getUint32(entry + 12, Endian.little);
      if (offset < directoryEnd || length < 12 || length > bytes.length - offset) {
        throw const ImageCodecException('Invalid ICO image range');
      }
      final Uint8List image = Uint8List.sublistView(bytes, offset, offset + length);
      final bool png = ImageFormat.png.matches(image);
      final int depth;
      if (png) {
        if (!_pngSize(image, width, height)) {
          continue;
        }
        depth = 32;
      } else {
        final int header = data.getUint32(offset, Endian.little);
        if (header != 12 && (header < 40 || header > length)) {
          continue;
        }
        depth = data.getUint16(offset + (header == 12 ? 10 : 14), Endian.little);
        if (!const [1, 4, 8, 16, 24, 32].contains(depth)) {
          continue;
        }
      }
      final int rank = width * height * 64 + depth;
      if (rank > bestRank) {
        best = IconFrame._(width: width, height: height, bytes: image, storage: png ? _Storage.png : _Storage.dib);
        bestRank = rank;
      }
    }
    return best ?? (throw const ImageCodecException('No supported ICO image'));
  }

  /// Matches the embedded dimensions before allocating the PNG scanlines.
  static bool _pngSize(Uint8List bytes, int width, int height) {
    if (bytes.length < 33) {
      return false;
    }
    final ByteData data = ByteData.sublistView(bytes);
    return data.getUint32(16) == width && data.getUint32(20) == height;
  }

  /// Pixel sizes of modern ICNS records, including double-density variants.
  static const Map<String, int> _sizes = {
    'ic04': 16,
    'ic05': 32,
    'icp4': 16,
    'icp5': 32,
    'icp6': 64,
    'ic07': 128,
    'ic08': 256,
    'ic09': 512,
    'ic10': 1024,
    'ic11': 32,
    'ic12': 64,
    'ic13': 256,
    'ic14': 512,
    'icsb': 18,
    'icsB': 36,
    'sb24': 24,
    'SB24': 48,
  };

  /// Sizes and opacity records for the older three-plane records.
  static const Map<String, (int, String)> _planes = {
    'is32': (16, 's8mk'),
    'il32': (32, 'l8mk'),
    'ih32': (48, 'h8mk'),
    'it32': (128, 't8mk'),
  };

  /// Finds the largest supported Apple image, skipping unrelated chunks.
  static IconFrame icns(Uint8List bytes) {
    if (!isIcns(bytes) || bytes.length < 8 || ByteData.sublistView(bytes).getUint32(4) != bytes.length) {
      throw const ImageCodecException('Invalid ICNS header');
    }
    final ByteData data = ByteData.sublistView(bytes);
    final Map<String, Uint8List> records = {};
    for (int offset = 8; offset < bytes.length;) {
      if (bytes.length - offset < 8) {
        throw const ImageCodecException('Truncated ICNS record');
      }
      final int length = data.getUint32(offset + 4);
      if (length < 8 || length > bytes.length - offset) {
        throw const ImageCodecException('Invalid ICNS record length');
      }
      final String tag = String.fromCharCodes(bytes, offset, offset + 4);
      if (_sizes.containsKey(tag) || _planes.containsKey(tag) || const ['s8mk', 'l8mk', 'h8mk', 't8mk'].contains(tag)) {
        records[tag] = Uint8List.sublistView(bytes, offset + 8, offset + length);
      }
      offset += length;
    }
    IconFrame? best;
    for (final MapEntry(key: tag, value: size) in _sizes.entries) {
      final Uint8List? image = records[tag];
      if (image == null || image.length < 4 || size <= (best?.width ?? 0)) {
        continue;
      }
      if (ImageFormat.png.matches(image) && _pngSize(image, size, size)) {
        best = IconFrame._(width: size, height: size, bytes: image, storage: _Storage.png);
      } else if (ByteData.sublistView(image).getUint32(0) == 0x41524742) {
        best = IconFrame._(width: size, height: size, bytes: Uint8List.sublistView(image, 4), storage: _Storage.argb);
      }
    }
    for (final MapEntry(key: tag, value: (size, mask)) in _planes.entries) {
      final Uint8List? image = records[tag];
      if (image == null || size <= (best?.width ?? 0)) {
        continue;
      }
      final bool prefix = tag == 'it32' && image.length >= 4 && ByteData.sublistView(image).getUint32(0) == 0;
      best = IconFrame._(width: size, height: size, bytes: prefix ? Uint8List.sublistView(image, 4) : image, storage: _Storage.rgb, mask: records[mask]);
    }
    return best ?? (throw const ImageCodecException('No supported ICNS image'));
  }

  /// Decodes straight RGBA, enforcing the caller's pixel budget first.
  Image decode({required int maxPixels}) {
    if (maxPixels < 1) {
      throw RangeError.range(maxPixels, 1, null, 'maxPixels');
    }
    if (width * height > maxPixels) {
      throw const ImageCodecException('Icon exceeds the pixel limit');
    }
    return switch (_storage) {
      _Storage.png => const PngCodec().decode(_bytes, decodeOptions: PngDecodeOptions(maxPixels: width * height)),
      _Storage.dib => _bitmap(),
      _Storage.rgb || _Storage.argb => _channels(),
    };
  }

  /// Reuses BMP's palette, bitfield and scanline handling for Windows DIBs.
  Image _bitmap() {
    final ByteData dib = ByteData.sublistView(_bytes);
    final int header = dib.getUint32(0, Endian.little);
    final bool core = header == 12;
    final int columns = core ? dib.getUint16(4, Endian.little) : dib.getInt32(4, Endian.little);
    final int rows = core ? dib.getUint16(6, Endian.little) : dib.getInt32(8, Endian.little);
    if (columns != width || rows.abs() != height * 2) {
      throw const ImageCodecException('ICO bitmap dimensions disagree with the directory');
    }
    final int bits = dib.getUint16(core ? 10 : 14, Endian.little);
    final int compression = core ? 0 : dib.getUint32(16, Endian.little);
    if (compression != 0 && compression != 3 && compression != 6) {
      throw const ImageCodecException('Unsupported ICO bitmap compression');
    }
    final int colors = core ? 0 : dib.getUint32(32, Endian.little);
    final int palette = colors == 0 && bits <= 8 ? 1 << bits : colors;
    final int fields = switch (compression) {
      3 when header < 52 => 12,
      6 when header < 52 => 16,
      6 when header < 56 => 4,
      _ => 0,
    };
    final int start = header + fields + palette * (core ? 3 : 4);
    final int stride = (width * bits + 31) ~/ 32 * 4;
    final int mask = start + stride * height;
    final int maskStride = (width + 31) ~/ 32 * 4;
    final bool maskless = bits == 32 && mask == _bytes.length;
    if (header > 124 || palette > 256 || (!maskless && _bytes.length - mask < maskStride * height)) {
      throw const ImageCodecException('Invalid ICO bitmap or mask length');
    }
    // A DIB stores a doubled height for the colour image and its AND mask.
    final Uint8List bmp = Uint8List(14 + mask)..setRange(14, 14 + mask, _bytes);
    final ByteData file = ByteData.sublistView(bmp)
      ..setUint16(0, 0x424d)
      ..setUint32(2, bmp.length, Endian.little)
      ..setUint32(10, start + 14, Endian.little);
    if (core) {
      file.setUint16(20, height, Endian.little);
    } else {
      file.setInt32(22, rows < 0 ? -height : height, Endian.little);
    }
    final Image image = const BmpCodec().decode(bmp, decodeOptions: BmpDecodeOptions(maxPixels: width * height));
    // Any meaningful alpha channel supersedes the one-bit mask. Check the
    // original DIB because BMP makes all-zero padding opaque.
    if (bits == 32) {
      for (int offset = start + 3; offset < mask; offset += 4) {
        if (_bytes[offset] != 0) {
          return image;
        }
      }
      // A maskless DIB relies solely on alpha. BMP treats all-zero alpha as
      // padding, so restore full transparency when no AND mask is present.
      if (maskless) {
        for (int offset = 3; offset < image.bytes.length; offset += 4) {
          image.bytes[offset] = 0;
        }
        return image;
      }
    }
    for (int y = 0; y < height; y++) {
      final int row = mask + (rows < 0 ? y : height - 1 - y) * maskStride;
      for (int x = 0; x < width; x++) {
        if ((_bytes[row + x ~/ 8] & (0x80 >> (x & 7))) != 0) {
          image.bytes[(y * width + x) * 4 + 3] = 0;
        }
      }
    }
    return image;
  }

  /// Expands the Apple run-length scheme one bounded colour plane at a time.
  Image _channels() {
    final int count = width * height;
    final Uint8List? mask = _mask;
    if (mask != null && mask.length != count) {
      throw const ImageCodecException('Invalid ICNS opacity mask');
    }
    final Uint8List rgba = Uint8List(count * 4);
    final bool argb = _storage == _Storage.argb;
    int offset = 0;
    for (final int channel in [if (argb) 3, 0, 1, 2]) {
      int pixel = 0;
      while (pixel < count) {
        if (offset >= _bytes.length) {
          throw const ImageCodecException('Truncated ICNS colour plane');
        }
        final int control = _bytes[offset++];
        final bool repeat = control >= 128;
        final int length = repeat ? control - 125 : control + 1;
        if (length > count - pixel || offset + (repeat ? 1 : length) > _bytes.length) {
          throw const ImageCodecException('Invalid ICNS run length');
        }
        for (int index = 0; index < length; index++) {
          rgba[(pixel + index) * 4 + channel] = _bytes[repeat ? offset : offset + index];
        }
        offset += repeat ? 1 : length;
        pixel += length;
      }
    }
    if (!argb) {
      for (int pixel = 0; pixel < count; pixel++) {
        rgba[pixel * 4 + 3] = mask?[pixel] ?? 255;
      }
    }
    return Image.fromRgba(width: width, height: height, bytes: rgba, copy: false);
  }
}

/// Payload layouts handled without platform codecs.
enum _Storage { png, dib, rgb, argb }
