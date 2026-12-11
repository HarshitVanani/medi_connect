import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Sends a file straight into ONE WhatsApp chat (Android).
///
/// Talks to MainActivity.kt over the "mediconnect/whatsapp" channel. The
/// Android side saves the bytes to the app's cache, then opens WhatsApp (or
/// WhatsApp Business) on the given number with the file and message attached.
/// The doctor only has to tap Send.
///
/// Returns false if WhatsApp isn't installed or the Android side is missing,
/// so the caller can fall back to the normal share sheet.
class WhatsAppFileSender {
  WhatsAppFileSender._();

  static const MethodChannel _ch = MethodChannel('mediconnect/whatsapp');

  static Future<bool> send({
    required Uint8List bytes,
    required String fileName,
    required String phoneDigits, // e.g. 919876543210
    required String message,
    String mimeType = 'application/pdf',
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final bool? ok = await _ch.invokeMethod<bool>('sendFile', <String, Object>{
        'bytes': bytes,
        'fileName': fileName,
        'phone': phoneDigits,
        'message': message,
        'mimeType': mimeType,
      });
      return ok ?? false;
    } on MissingPluginException {
      debugPrint('MEDICONNECT ERROR (whatsapp): MainActivity.kt channel not found');
      return false;
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (whatsapp): $e');
      return false;
    }
  }
}
