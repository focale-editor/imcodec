# 📰 Imcodec changelog

## v0.5.11
Released on December 29, 2026.

* **FEAT**: Added ICO and ICNS decoding and multi-resolution encoding. ([#4c14e08](https://github.com/focale-editor/imcodec/commit/4c14e08))

## v0.5.10
Released on December 13, 2026.

* **FEAT**: Added on-demand PhotoMetadata reading and preserved JPEG orientation across XMP segments. ([#54d9bdb](https://github.com/focale-editor/imcodec/commit/54d9bdb))

## v0.5.9
Released on November 15, 2026.

* **FEAT**: Now decoding CIELab and ICCLab TIFF images into a Lab color model. ([#569d887](https://github.com/focale-editor/imcodec/commit/569d887))

## v0.5.8
Released on November 8, 2026.

* **FEAT**: Now restoring the declared width after VP8L palette expansion, including compressed alpha and multi-row decode caches. ([#2d5ca0a](https://github.com/focale-editor/imcodec/commit/2d5ca0a))

## v0.5.7
Released on November 5, 2026.

* **FEAT**: Added bounded packed JBIG2 decoding for PDF hosts, with explicit sample polarity and normalized row padding. ([#a10ed9b](https://github.com/focale-editor/imcodec/commit/a10ed9b))

## v0.5.6
Released on November 5, 2026.

* **FEAT**: Added JBIG2 support. ([#a40379f](https://github.com/focale-editor/imcodec/commit/a40379f))

## v0.5.5
Released on October 22, 2026.

* **FEAT**: Added Photoshop tags and big-endian encoding. ([#3f9311e](https://github.com/focale-editor/imcodec/commit/3f9311e))

## v0.5.4
Released on October 21, 2026.

* **FIX**: Preserving ICC profiles during encoding. ([#2440f45](https://github.com/focale-editor/imcodec/commit/2440f45))

## v0.5.3
Released on October 5, 2026.

* **DOCS**: Updated package overview screenshot. ([#b8d4635](https://github.com/focale-editor/imcodec/commit/b8d4635))

## v0.5.2
Released on October 1, 2026.

* **FIX**: Fixed a wrong import. ([#6a84a25](https://github.com/focale-editor/imcodec/commit/6a84a25))

## v0.5.1
Released on October 1, 2026.

* **FIX**: Fixed a problem with parallel runners, making them incompatible with WASM. ([#1d78780](https://github.com/focale-editor/imcodec/commit/1d78780))

## v0.5.0
Released on September 24, 2026.

* **BREAKING REFACTOR**: Removed `createDecodeOptions` and `createEncodeOptions` in favor of a `defaultOptions` field. ([#1380ab7](https://github.com/focale-editor/imcodec/commit/1380ab7))

## v0.4.7
Released on September 22, 2026.

* **FIX**: Fixed OpenEXR encoding and decoding on the Web with a bounded two-word offset adapter. ([#429705d](https://github.com/focale-editor/imcodec/commit/429705d))
* **FIX**: Fixed OpenEXR encoding and decoding on the Web with a bounded two-word offset adapter. Other platforms retain native 64-bit accessors. ([#8fe2f39](https://github.com/focale-editor/imcodec/commit/8fe2f39))

## v0.4.6
Released on September 17, 2026.

* **FEAT**: Added `PngEncodeOptions.fast()` for level-one lossless PNG encoding while preserving the default compression level. ([#0df12b7](https://github.com/focale-editor/imcodec/commit/0df12b7))
* **CHORE**: Accelerating eight-bit OpenEXR encoding with exact sRGB and alpha half-float lookup tables. ([#d7b2014](https://github.com/focale-editor/imcodec/commit/d7b2014))

## v0.4.5
Released on September 17, 2026.

* **FEAT**: Added pixel density encoding and metadata inspection for image resolution, orientation, and Extended XMP. ([#6c9eb4c](https://github.com/focale-editor/imcodec/commit/6c9eb4c))

## v0.4.4
Released on September 13, 2026.

* **FIX**: Fixed GIF LZW end code size when the dictionary widens after the final code. ([#5c28638](https://github.com/focale-editor/imcodec/commit/5c28638))

## v0.4.3
Released on September 13, 2026.

* **DOCS**: Added contributing guide, package screenshot, and pubspec metadata. ([#dbd3b56](https://github.com/focale-editor/imcodec/commit/dbd3b56))

## v0.4.2
Released on September 10, 2026.

* **FEAT**: QOI and TGA are now inspectable ! ([#5cf46e6](https://github.com/focale-editor/imcodec/commit/5cf46e6))

## v0.4.1
Released on September 10, 2026.

* **REFACTOR**: Removed `supportsDecoding` which was not meaningful anymore. ([#781f1c4](https://github.com/focale-editor/imcodec/commit/781f1c4))

## v0.4.0
Released on September 10, 2026.

* **BREAKING REFACTOR**: Made `ImageFormat` an extensible immutable class whose instances provide their signature matcher. Existing format constants remain available; `ImageFormat.values` moves to the dynamic `ImageFormatRegistry.formats`, while enum-specific `index` and exhaustive switches must migrate. External packages define and register their own formats. ([#1b2ffab](https://github.com/focale-editor/imcodec/commit/1b2ffab))

## v0.3.4
Released on September 7, 2026.

* **FEAT**: `inspectImage` now retains bounded immutable EXIF, IPTC-IIM, and XMP packets from PNG, JPEG, TIFF, and WebP containers. ([#0ce9633](https://github.com/focale-editor/imcodec/commit/0ce9633))

## v0.3.3
Released on September 6, 2026.

* **FEAT**: Added bounded pure-Dart OpenEXR scan-line import for uncompressed, RLE, ZIPS, and ZIP blocks, plus half-float uncompressed/ZIPS/ZIP export. ([#06d1983](https://github.com/focale-editor/imcodec/commit/06d1983))

## v0.3.2
Released on September 2, 2026.

* **FEAT**: Added metadata-aware decoding that preserves ICC profiles, CMYK process channels, unsigned 16-bit samples, and TIFF float32 samples. ([#2837b73](https://github.com/focale-editor/imcodec/commit/2837b73))
* **FIX**: Fixed Adobe APP14 marker parsing, which required a padding byte the segment does not carry. ([#6d58878](https://github.com/focale-editor/imcodec/commit/6d58878))

## v0.3.1
Released on August 29, 2026.

* **FEAT**: Added static GIF encoding and first-frame GIF decoding. ([#756a7f6](https://github.com/focale-editor/imcodec/commit/756a7f6))

## v0.3.0
Released on August 28, 2026.

* **BREAKING REFACTOR**: Updated `zcodec`. ([#4d80530](https://github.com/focale-editor/imcodec/commit/4d80530))

## v0.2.0
Released on August 27, 2026.

* **FEAT**: Added a lossy WebP encoder. ([#1755f14](https://github.com/focale-editor/imcodec/commit/1755f14))
* **FEAT**: Added parallel encoding support via `ParallelRunner` for JPEG, JPEG XL, PNG, and WebP. ([#a2d71ff](https://github.com/focale-editor/imcodec/commit/a2d71ff))
* **FIX**: Fixed exports of the root library. ([#74383db](https://github.com/focale-editor/imcodec/commit/74383db))
* **CHORE**: Improved encoding and decoding speed for JPEG XL. ([#5777ffc](https://github.com/focale-editor/imcodec/commit/5777ffc))
* **CHORE**: Improved encoding and decoding speed for various formats. ([#576d4bb](https://github.com/focale-editor/imcodec/commit/576d4bb))
* **CHORE**: Improved the WebP encoder. ([#63ef3d5](https://github.com/focale-editor/imcodec/commit/63ef3d5))
* **BREAKING REFACTOR**: Refactored the codecs behavior by adding a true `Codec`, a decoder and an encoder. ([#93eae02](https://github.com/focale-editor/imcodec/commit/93eae02))
* **REFACTOR**: Improved JPEG and WEBP codecs coding style. ([#3c4dcc0](https://github.com/focale-editor/imcodec/commit/3c4dcc0))

## v0.1.5
Released on August 25, 2026.

* **FEAT**: Added pure-Dart JPEG XL import for Modular and VarDCT codestreams and containers, plus lossless Modular RGBA export. ([#84d9de6](https://github.com/focale-editor/imcodec/commit/84d9de6))

## v0.1.4
Released on August 25, 2026.

* **CHORE**: Added `build` to `.pubignore`. ([#6eba251](https://github.com/focale-editor/imcodec/commit/6eba251))
* **CHORE**: Ignored some files for publishing on pub.dev. ([#d1ce6aa](https://github.com/focale-editor/imcodec/commit/d1ce6aa))

## v0.1.3
Released on August 24, 2026.

* **CHORE**: Added an example. ([#dbec106](https://github.com/focale-editor/imcodec/commit/dbec106))
* **CHORE**: Updated `zcodec` constraint. ([#92855f6](https://github.com/focale-editor/imcodec/commit/92855f6))

## v0.1.2
Released on August 23, 2026.

* **CHORE**: Updated README. ([#fb295e1](https://github.com/focale-editor/imcodec/commit/fb295e1))

## v0.1.1
Released on August 23, 2026.

* **CHORE**: Updated dependencies. ([#8e0c0b0](https://github.com/focale-editor/imcodec/commit/8e0c0b0))

## v0.1.0
Released on August 22, 2026.

* **Initial release.**
