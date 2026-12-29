import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:imcodec/imcodec.dart';

/// Builds a minimal ICNS with an explicit directory, independently of the encoder.
Uint8List _icns(Map<String, List<int>> chunks) {
  final BytesBuilder body = BytesBuilder();
  for (final MapEntry(key: type, value: data) in chunks.entries) {
    body
      ..add(type.codeUnits)
      ..add((ByteData(4)..setUint32(0, data.length + 8)).buffer.asUint8List())
      ..add(data);
  }
  return Uint8List.fromList([...'icns'.codeUnits, ...(ByteData(4)..setUint32(0, body.length + 8)).buffer.asUint8List(), ...body.takeBytes()]);
}

/// Makes a single-entry Windows directory with a known payload.
Uint8List _ico(List<int> data, {required int side, required int bits}) {
  final ByteData header = ByteData(22)
    ..setUint16(2, 1, Endian.little)
    ..setUint16(4, 1, Endian.little)
    ..setUint8(6, side)
    ..setUint8(7, side)
    ..setUint16(10, 1, Endian.little)
    ..setUint16(12, bits, Endian.little)
    ..setUint32(14, data.length, Endian.little)
    ..setUint32(18, 22, Endian.little);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...data]);
}

/// Creates a Windows bitmap header including the doubled mask height.
Uint8List _dib(int bits) =>
    (ByteData(40)
          ..setUint32(0, 40, Endian.little)
          ..setInt32(4, 2, Endian.little)
          ..setInt32(8, 4, Endian.little)
          ..setUint16(12, 1, Endian.little)
          ..setUint16(14, bits, Endian.little))
        .buffer
        .asUint8List();

void main() {
  for (final ImageFormat format in [ImageFormat.ico, ImageFormat.icns]) {
    test('${format.name} round trips with straight alpha at both bitmap and PNG sizes', () {
      for (final int side in [16, 32, 256]) {
        final Image input = Image(width: side, height: side);
        input.setPixelRgba(0, 0, 19, 62, 241, 97);
        input.setPixelRgba(3, 5, 37, 89, 11, 255);
        final Uint8List encoded = encodeImage(input, format: format);
        final Uint8List view = Uint8List.sublistView(Uint8List.fromList([0, ...encoded]), 1);
        expect(ImageFormat.sniff(view), format);
        final DecodedImageMetadata metadata = inspectImage(view)!;
        expect((metadata.width, metadata.height), (side, side));
        expect(decodeImage(view).bytes, input.bytes);
        expect(decodeImageData(view).bytes, input.bytes);
        expect(() => decodeImageData(view, maxDecodedBytes: side * side * 4 - 1), throwsA(isA<ImageCodecException>()));
        expect(() => decodeImage(view, options: RasterDecodeOptions(maxPixels: side * side - 1)), throwsA(isA<ImageCodecException>()));
      }
    });
    test('${format.name} centres non-square content and never stretches tiny images', () {
      final Image source = Image(width: 2, height: 4)..setPixelRgba(0, 0, 1, 2, 3, 255);
      final Image decoded = decodeImage(encodeImage(source, format: format));
      expect((decoded.width, decoded.height), (16, 16));
      expect(decoded.bytes.where((value) => value != 0), [1, 2, 3, 255]);
      expect(decoded.bytes[(6 * 16 + 7) * 4 + 3], 255);
    });
  }

  test('ICO reads a one-bit palette and a bottom-up, padded AND mask', () {
    final Uint8List encoded = _ico(
      [
        ..._dib(1),
        0,
        0,
        255,
        0,
        255,
        0,
        0,
        0,
        0x80,
        0,
        0,
        0,
        0x40,
        0,
        0,
        0,
        0x40,
        0,
        0,
        0,
        0x80,
        0,
        0,
        0,
      ],
      side: 2,
      bits: 1,
    );
    expect(decodeIco(encoded).bytes, [255, 0, 0, 0, 0, 0, 255, 255, 0, 0, 255, 255, 255, 0, 0, 0]);
  });
  test('ICO distinguishes unused bitmap padding from meaningful alpha', () {
    final Uint8List icon = _ico([..._dib(32), ...List.filled(16, 0), ...List.filled(8, 255)], side: 2, bits: 32);
    expect(decodeIco(icon).bytes, List.filled(16, 0));
    icon[22 + 40 + 3] = 123;
    expect(decodeIco(icon).bytes[11], 123);
  });
  test('ICO retains fully transparent pixels in maskless 32-bit bitmaps', () {
    final Uint8List icon = _ico([..._dib(32), ...List.filled(16, 0)], side: 2, bits: 32);
    expect(decodeIco(icon).bytes, everyElement(0));
  });
  test('ICO accepts a PNG even for a small directory entry', () {
    final Uint8List png = encodePng(Image(width: 16, height: 16));
    expect(decodeIco(_ico(png, side: 16, bits: 32)).width, 16);
    expect(() => decodeIco(_ico(png, side: 32, bits: 32)), throwsA(isA<ImageCodecException>()));
  });
  test('ICNS skips auxiliary and unsupported records and reads ARGB runs', () {
    final Uint8List encoded = _icns({
      'TOC ': [],
      'ic10': [0, 0, 0, 12, 106, 80, 32, 32],
      'ic04': [
        ...'ARGB'.codeUnits,
        for (final int value in [71, 1, 2, 3]) ...[253, value, 253, value],
      ],
    });
    expect(decodeIcns(encoded).bytes.take(4), [1, 2, 3, 71]);
  });
  test('Both readers reject broken directories and truncated payloads', () {
    final Uint8List badOffset = encodeIco(Image(width: 16, height: 16))..[18] = 0;
    final Uint8List shortRecord = encodeIcns(Image(width: 16, height: 16));
    ByteData.sublistView(shortRecord).setUint32(12, 0);
    for (final Uint8List malformed in [
      badOffset,
      shortRecord,
      _ico(_dib(4), side: 2, bits: 4),
      _icns({
        'is32': [255, 3, 255, 4],
      }),
      _icns({
        'is32': [253, 1],
        's8mk': [1],
      }),
      _icns({'ic10': []}),
    ]) {
      expect(() => decodeImage(malformed), throwsA(isA<ImageCodecException>()));
    }
    expect(ImageFormat.sniff(Uint8List.fromList([0, 0, 2, 0, 1, 0])), isNull);
  });
}
