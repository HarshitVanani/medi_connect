import 'package:url_launcher/url_launcher.dart';

/// Online consultations happen on WhatsApp.
///
/// When the doctor calls an online patient in, the app opens a WhatsApp chat
/// with the patient's registered number. WhatsApp has no link that starts a
/// call directly, so the doctor taps the video-call icon at the top of the chat.
class VideoCall {
  VideoCall._();

  /// Opens a WhatsApp chat with [phone]. A plain 10-digit Indian number gets
  /// the +91 country code added. Returns false if WhatsApp could not open.
  /// "98765 43210" / "098765..." / "+91 98765..." -> "919876543210"
  static String waNumber(String phone) {
    String digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 10) digits = '91$digits';
    if (digits.length == 11 && digits.startsWith('0')) {
      digits = '91${digits.substring(1)}';
    }
    return digits;
  }

  static Future<bool> openWhatsApp(String phone) {
    final String digits = waNumber(phone);
    final Uri uri = Uri.parse(
      'https://wa.me/$digits?text=${Uri.encodeComponent('Hello, this is your doctor from MediConnect. I am starting your video consultation now.')}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Opens the chat with [text] already typed in the message box.
  static Future<bool> openWhatsAppWithText(String phone, String text) {
    final Uri uri = Uri.parse(
      'https://wa.me/${waNumber(phone)}?text=${Uri.encodeComponent(text)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
