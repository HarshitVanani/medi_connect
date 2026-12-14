import 'dart:typed_data';

import 'lab_value.dart';

/// Web: Google ML Kit text recognition runs only in the Android / iOS app.
/// On the web the doctor types the values by hand on the same screen.
class LabReader {
  LabReader._();

  static const bool supported = false;

  static Future<List<LabValue>> read(
    List<Uint8List> pages, {
    bool female = false,
    void Function(int done, int total)? onProgress,
  }) async {
    throw UnsupportedError('Automatic reading runs in the MediConnect Android app.');
  }
}
