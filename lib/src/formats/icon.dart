part of 'image_format.dart';

/// Icon signatures and the dimensions of the representation returned by decode.
final class _IconFormat extends ImageFormat with InspectableFormat {
  /// Creates a Windows icon format.
  const _IconFormat.ico() : super(name: 'ico');

  /// Creates an Apple icon format.
  const _IconFormat.icns() : super(name: 'icns');

  @override
  bool matches(Uint8List bytes) => identical(this, ImageFormat.ico) ? IconFrame.isIco(bytes) : IconFrame.isIcns(bytes);

  @override
  DecodedImageMetadata inspect(Uint8List bytes, int maxIccProfileBytes, int maxDescriptiveMetadataBytes) {
    final IconFrame frame = identical(this, ImageFormat.ico) ? IconFrame.ico(bytes) : IconFrame.icns(bytes);
    return DecodedImageMetadata(
      width: frame.width,
      height: frame.height,
      bitsPerChannel: 8,
      colorModel: DecodedColorModel.rgb,
    );
  }
}
