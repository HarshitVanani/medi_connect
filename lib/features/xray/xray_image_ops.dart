import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Cuts the square [crop] = [left, top, width, height] (fractions of the
/// page) out of an image and returns it as a JPEG (at most 1024 px).
Future<Uint8List> cropXray(Uint8List bytes, List<double> crop) =>
    compute(_cropJob, <String, Object>{'b': bytes, 'c': crop});

Uint8List _cropJob(Map<String, Object> m) {
  img.Image? im = img.decodeImage(m['b']! as Uint8List);
  if (im == null) return m['b']! as Uint8List;
  im = img.bakeOrientation(im);
  final List<double> c = (m['c']! as List<dynamic>).cast<double>();
  int x = (c[0] * im.width).round(), y = (c[1] * im.height).round();
  int w = (c[2] * im.width).round(), h = (c[3] * im.height).round();
  x = x.clamp(0, im.width - 1);
  y = y.clamp(0, im.height - 1);
  w = w.clamp(1, im.width - x);
  h = h.clamp(1, im.height - y);
  im = img.copyCrop(im, x: x, y: y, width: w, height: h);
  if (im.width > 1024) im = img.copyResize(im, width: 1024, interpolation: img.Interpolation.average);
  return img.encodeJpg(im, quality: 92);
}
