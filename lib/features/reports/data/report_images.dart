
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:printing/printing.dart';

/// Shrinks report images so each page fits comfortably in one Firestore
/// document (limit 1 MB; we aim for under ~500 KB per page).
class ReportImages {
  ReportImages._();

  static const int maxPages = 5;
  static const int _maxWidth = 1400;
  static const int _targetBytes = 500 * 1024;
  /// Largest original photo or PDF the app will process.
  static const int maxInputBytes = 25 * 1024 * 1024;

  /// Re-encodes a photo as a compressed JPEG page.
  static Future<Uint8List> compressPhoto(Uint8List bytes) =>
      compute(_compressEncoded, bytes);

  /// Small preview (about 240 px wide) for lists.
  static Future<Uint8List> thumbnail(Uint8List jpeg) => compute(_thumb, jpeg);

  /// Turns the first [maxPages] pages of a PDF into compressed JPEG pages.
  static Future<List<Uint8List>> pdfPages(Uint8List pdf) async {
    // A real PDF starts with "%PDF" (checked by content, not the file name).
    if (pdf.length < 5 || pdf[0] != 0x25 || pdf[1] != 0x50 || pdf[2] != 0x44 || pdf[3] != 0x46) {
      throw const FormatException('This file is not a PDF.');
    }
    if (pdf.length > maxInputBytes) {
      throw const FormatException('This PDF is too large (over 25 MB).');
    }
    final List<Uint8List> out = <Uint8List>[];
    await for (final PdfRaster page in Printing.raster(pdf, dpi: 150)) {
      out.add(await compute(_encodeRaw, <String, Object>{
        'w': page.width,
        'h': page.height,
        'px': page.pixels,
      }));
      if (out.length >= maxPages) break;
    }
    return out;
  }
}

Uint8List _shrink(img.Image image) {
  img.Image im = image;
  // Privacy: drop all EXIF metadata (GPS location, phone model, time).
  im.exif = img.ExifData();
  if (im.width > ReportImages._maxWidth) {
    im = img.copyResize(im, width: ReportImages._maxWidth);
  }
  int q = 70;
  Uint8List jpg = img.encodeJpg(im, quality: q);
  // Lower the quality first, then the size, until the page is small enough.
  while (jpg.length > ReportImages._targetBytes) {
    if (q > 40) {
      q -= 10;
    } else {
      im = img.copyResize(im, width: (im.width * 0.8).round());
    }
    im.exif = img.ExifData();
    jpg = img.encodeJpg(im, quality: q);
    if (im.width < 500) break;
  }
  return jpg;
}

Uint8List _compressEncoded(Uint8List bytes) {
  // Only real images are accepted: anything the decoder can't read (a renamed
  // file, a corrupt or unsupported format) is refused instead of uploaded as is.
  if (bytes.length > ReportImages.maxInputBytes) {
    throw const FormatException('This photo is too large (over 25 MB).');
  }
  final img.Image? decoded = img.decodeImage(bytes);
  if (decoded == null) {
    throw const FormatException('This file is not a supported image. Please choose a JPG or PNG photo.');
  }
  return _shrink(img.bakeOrientation(decoded));
}

Uint8List _encodeRaw(Map<String, Object> m) {
  final Uint8List px = m['px']! as Uint8List;
  final img.Image im = img.Image.fromBytes(
    width: m['w']! as int,
    height: m['h']! as int,
    bytes: px.buffer,
    bytesOffset: px.offsetInBytes,
    numChannels: 4,
  );
  // PDF pages can have a transparent background, which JPEG would turn
  // black: paint them onto white first.
  final img.Image white = img.Image(width: im.width, height: im.height);
  img.fill(white, color: img.ColorRgb8(255, 255, 255));
  img.compositeImage(white, im);
  return _shrink(white);
}

Uint8List _thumb(Uint8List jpeg) {
  final img.Image? d = img.decodeImage(jpeg);
  if (d == null) return Uint8List(0);
  return img.encodeJpg(img.copyResize(d, width: 240), quality: 50);
}
