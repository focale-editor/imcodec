import 'dart:typed_data';

import 'package:imcodec/src/codecs/icon/decoder.dart';
import 'package:imcodec/src/codecs/icon/encoder.dart';
import 'package:imcodec/src/codecs/raster_codec.dart';
import 'package:imcodec/src/formats/image_format.dart';
import 'package:imcodec/src/image.dart';

/// Multi-resolution icon container, decoded as a single RGBA image.
final class IconCodec extends RasterCodec<RasterEncodeOptions, IconEncoder, RasterDecodeOptions, IconDecoder> {
  /// Reads and writes Windows icons.
  const IconCodec.ico() : super(format: ImageFormat.ico, rasterEncoder: const IconEncoder.ico(), rasterDecoder: const IconDecoder.ico());

  /// Reads and writes Apple icons.
  const IconCodec.icns() : super(format: ImageFormat.icns, rasterEncoder: const IconEncoder.icns(), rasterDecoder: const IconDecoder.icns());
}

/// Reads the largest supported representation stored in an icon.
final class IconDecoder extends RasterDecoder<RasterDecodeOptions> {
  /// Selects the appropriate directory layout.
  final ImageFormat _format;

  /// Creates a Windows icon decoder.
  const IconDecoder.ico() : _format = ImageFormat.ico, super(defaultDecodeOptions: const RasterDecodeOptions());

  /// Creates an Apple icon decoder.
  const IconDecoder.icns() : _format = ImageFormat.icns, super(defaultDecodeOptions: const RasterDecodeOptions());

  @override
  Image decodeWithOptions(Uint8List input, RasterDecodeOptions options) {
    final IconFrame frame = _format == ImageFormat.ico ? IconFrame.ico(input) : IconFrame.icns(input);
    return frame.decode(maxPixels: options.maxPixels);
  }
}

/// Encodes the standard sizes that fit the input, with transparent padding.
final class IconEncoder extends RasterEncoder<RasterEncodeOptions> {
  /// Selects the appropriate directory layout.
  final ImageFormat _format;

  /// Creates a Windows icon encoder.
  const IconEncoder.ico() : _format = ImageFormat.ico, super(defaultEncodeOptions: const RasterEncodeOptions());

  /// Creates an Apple icon encoder.
  const IconEncoder.icns() : _format = ImageFormat.icns, super(defaultEncodeOptions: const RasterEncodeOptions());

  @override
  Uint8List encodeWithOptions(Image input, RasterEncodeOptions options) =>
      _format == ImageFormat.ico ? IconContainerEncoder.encodeIco(input.bytes, input.width, input.height) : IconContainerEncoder.encodeIcns(input.bytes, input.width, input.height);
}
