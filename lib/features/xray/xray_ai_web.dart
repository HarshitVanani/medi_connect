import 'dart:typed_data';

import 'xray_result.dart';

/// Web: the X-ray models need TensorFlow Lite, which runs only in the
/// Android / iOS app. Readings saved from the phone still show here.
class XrayAi {
  XrayAi._();
  static final XrayAi instance = XrayAi._();

  static const double minChestConfidence = 0.90;
  static const bool supported = false;

  Future<XrayAiResult> analyze(Uint8List imageBytes, {int page = 0}) async {
    throw UnsupportedError('X-ray AI runs in the MediConnect Android app.');
  }
}
