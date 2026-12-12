part of 'image_format.dart';

/// Joint Photographic Experts Group format.
final class _JpegFormat extends ImageFormat with InspectableFormat {
  /// Creates a Joint Photographic Experts Group format.
  const _JpegFormat() : super(name: 'jpeg');

  @override
  bool matches(Uint8List bytes) => bytes.length >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff;

  @override
  DecodedImageMetadata inspect(Uint8List bytes, int maxIccProfileBytes, int maxDescriptiveMetadataBytes) {
    if (bytes.lengthInBytes < 4 || bytes[0] != 0xff || bytes[1] != 0xd8) {
      throw const ImageCodecException('Invalid JPEG signature');
    }
    final Map<int, Uint8List> chunks = {};
    int expectedChunks = 0;
    int totalProfileBytes = 0;
    int? width;
    int? height;
    int? bitsPerChannel;
    int? componentCount;
    final JpegMetadataReader metadata = JpegMetadataReader(maximumBytes: maxDescriptiveMetadataBytes);
    double? jfifHorizontalPixelsPerInch;
    double? jfifVerticalPixelsPerInch;
    int offset = 2;
    while (offset < bytes.lengthInBytes) {
      while (offset < bytes.lengthInBytes && bytes[offset] != 0xff) {
        offset++;
      }
      while (offset < bytes.lengthInBytes && bytes[offset] == 0xff) {
        offset++;
      }
      if (offset >= bytes.lengthInBytes) {
        break;
      }
      final int marker = bytes[offset++];
      if (marker == 0xd9 || marker == 0xda) {
        break;
      }
      if (marker == 0x01 || marker >= 0xd0 && marker <= 0xd7) {
        continue;
      }
      if (offset > bytes.lengthInBytes - 2) {
        throw const ImageCodecException('The JPEG segment header is truncated');
      }
      final int segmentLength = (bytes[offset] << 8) | bytes[offset + 1];
      if (segmentLength < 2 || offset > bytes.lengthInBytes - segmentLength) {
        throw const ImageCodecException('The JPEG segment payload is truncated');
      }
      final int payload = offset + 2;
      final int payloadLength = segmentLength - 2;
      if (_isJpegFrameMarker(marker)) {
        if (payloadLength < 6) {
          throw const ImageCodecException('The JPEG frame header is truncated');
        }
        bitsPerChannel = bytes[payload];
        height = (bytes[payload + 1] << 8) | bytes[payload + 2];
        width = (bytes[payload + 3] << 8) | bytes[payload + 4];
        componentCount = bytes[payload + 5];
      } else if (marker == 0xe0 && payloadLength >= 12 && _matchesAscii(bytes, payload, 'JFIF\u0000')) {
        final int unit = bytes[payload + 7];
        final int horizontal = (bytes[payload + 8] << 8) | bytes[payload + 9];
        final int vertical = (bytes[payload + 10] << 8) | bytes[payload + 11];
        final double scale = unit == 2 ? 2.54 : 1;
        if ((unit == 1 || unit == 2) && horizontal > 0 && vertical > 0) {
          jfifHorizontalPixelsPerInch = horizontal * scale;
          jfifVerticalPixelsPerInch = vertical * scale;
        }
      } else if (marker == 0xe2 && payloadLength >= 14 && _matchesAscii(bytes, payload, 'ICC_PROFILE\u0000')) {
        final int sequence = bytes[payload + 12];
        final int count = bytes[payload + 13];
        if (sequence < 1 || count < 1 || sequence > count || expectedChunks != 0 && count != expectedChunks || chunks.containsKey(sequence)) {
          throw const ImageCodecException('JPEG has invalid ICC chunk ordering');
        }
        expectedChunks = count;
        final Uint8List chunk = Uint8List.fromList(
          bytes.sublist(payload + 14, offset + segmentLength),
        );
        totalProfileBytes += chunk.lengthInBytes;
        if (totalProfileBytes > maxIccProfileBytes) {
          throw const ImageCodecException(
            'The JPEG ICC profile exceeds the configured limit',
          );
        }
        chunks[sequence] = chunk;
      } else if (marker == 0xe1 || marker == 0xed) {
        _readMetadata(() => metadata.addSegment(marker, Uint8List.sublistView(bytes, payload, payload + payloadLength)));
      }
      offset += segmentLength;
    }
    if (width == null || height == null || bitsPerChannel == null || componentCount == null) {
      throw const ImageCodecException('JPEG is missing its frame header');
    }
    final Uint8List? iccProfile = _joinIccChunks(
      chunks,
      expectedChunks,
      totalProfileBytes,
    );
    final Uint8List? extendedXmpMetadata = _readMetadata(metadata.assembleExtension);
    final ExifImageInfo exif = ExifMetadataCodec.imageInfo(metadata.exif);
    return DecodedImageMetadata(
      width: width,
      height: height,
      bitsPerChannel: bitsPerChannel,
      colorModel: componentCount == 4 ? DecodedColorModel.cmyk : DecodedColorModel.rgb,
      iccProfile: iccProfile,
      exifMetadata: metadata.exif,
      iptcMetadata: metadata.iptc,
      xmpMetadata: metadata.xmp,
      extendedXmpMetadata: extendedXmpMetadata,
      orientation: exif.orientation,
      horizontalPixelsPerInch: exif.horizontalPixelsPerInch ?? jfifHorizontalPixelsPerInch,
      verticalPixelsPerInch: exif.verticalPixelsPerInch ?? jfifVerticalPixelsPerInch,
    );
  }

  /// Whether [marker] starts a JPEG frame carrying precision and dimensions.
  bool _isJpegFrameMarker(int marker) => marker >= 0xc0 && marker <= 0xcf && marker != 0xc4 && marker != 0xc8 && marker != 0xcc;

  /// Joins a complete set of ordered ICC chunks.
  Uint8List? _joinIccChunks(
    Map<int, Uint8List> chunks,
    int expectedChunks,
    int length,
  ) {
    if (expectedChunks == 0) {
      return null;
    }
    if (chunks.length != expectedChunks) {
      throw const ImageCodecException('The JPEG ICC profile is incomplete');
    }
    final Uint8List result = Uint8List(length);
    int offset = 0;
    for (int sequence = 1; sequence <= expectedChunks; sequence++) {
      final Uint8List? chunk = chunks[sequence];
      if (chunk == null) {
        throw const ImageCodecException('The JPEG ICC profile is incomplete');
      }
      result.setAll(offset, chunk);
      offset += chunk.lengthInBytes;
    }
    return result;
  }
}
