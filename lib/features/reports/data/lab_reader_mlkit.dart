import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'lab_parser.dart';
import 'lab_value.dart';

/// Reads the values on a lab report with Google ML Kit (on the phone,
/// offline, free) and compares each with its normal range.
class LabReader {
  LabReader._();

  /// Text recognition runs on this platform.
  static const bool supported = true;

  static Future<List<LabValue>> read(
    List<Uint8List> pages, {
    bool female = false,
    void Function(int done, int total)? onProgress,
  }) async {
    final TextRecognizer recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final Directory dir = await Directory.systemTemp.createTemp('mc_lab');
    final List<String> rows = <String>[];
    try {
      for (int i = 0; i < pages.length; i++) {
        final File f = File('${dir.path}/page_$i.jpg');
        await f.writeAsBytes(pages[i], flush: true);
        final RecognizedText text =
            await recognizer.processImage(InputImage.fromFilePath(f.path));
        rows.addAll(rowsOf(text));
        onProgress?.call(i + 1, pages.length);
      }
    } finally {
      await recognizer.close();
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    }
    return LabParser.parseRows(rows, female: female);
  }

  /// ML Kit returns columns as separate pieces of text. This puts the pieces
  /// that sit on the same printed line back together (left to right), even
  /// when the photo is slightly tilted.
  static List<String> rowsOf(RecognizedText text) {
    final List<_Piece> pieces = <_Piece>[];
    for (final TextBlock b in text.blocks) {
      for (final TextLine l in b.lines) {
        final List<math.Point<int>> c = l.cornerPoints;
        if (c.length < 4 || l.text.trim().isEmpty) continue;
        final double cx = (c[0].x + c[1].x + c[2].x + c[3].x) / 4;
        final double cy = (c[0].y + c[1].y + c[2].y + c[3].y) / 4;
        final double w = math.sqrt(math.pow(c[1].x - c[0].x, 2) + math.pow(c[1].y - c[0].y, 2));
        final double h = math.sqrt(math.pow(c[3].x - c[0].x, 2) + math.pow(c[3].y - c[0].y, 2));
        final double angle = math.atan2((c[1].y - c[0].y).toDouble(), (c[1].x - c[0].x).toDouble());
        pieces.add(_Piece(l.text.trim(), cx, cy, w, h, angle));
      }
    }
    if (pieces.isEmpty) return <String>[];

    // Page tilt: median angle of the wider pieces.
    final List<double> angles = pieces
        .where((_Piece p) => p.w > 2 * p.h)
        .map((_Piece p) => p.angle)
        .toList()
      ..sort();
    final double tilt = angles.isEmpty ? 0 : angles[angles.length ~/ 2];
    final double sinT = math.sin(tilt), cosT = math.cos(tilt);
    for (final _Piece p in pieces) {
      p.rx = p.cx * cosT + p.cy * sinT;
      p.ry = -p.cx * sinT + p.cy * cosT;
    }

    final List<double> heights = pieces.map((_Piece p) => p.h).toList()..sort();
    final double lineH = heights[heights.length ~/ 2];

    pieces.sort((_Piece a, _Piece b) => a.ry.compareTo(b.ry));
    final List<List<_Piece>> rows = <List<_Piece>>[];
    for (final _Piece p in pieces) {
      if (rows.isNotEmpty) {
        final List<_Piece> last = rows.last;
        final double mean =
            last.map((_Piece q) => q.ry).reduce((double a, double b) => a + b) / last.length;
        if ((p.ry - mean).abs() < lineH * 0.55) {
          last.add(p);
          continue;
        }
      }
      rows.add(<_Piece>[p]);
    }
    return rows.map((List<_Piece> r) {
      r.sort((_Piece a, _Piece b) => a.rx.compareTo(b.rx));
      return r.map((_Piece p) => p.text).join('   ');
    }).toList();
  }
}

class _Piece {
  final String text;
  final double cx, cy, w, h, angle;
  double rx = 0, ry = 0;

  _Piece(this.text, this.cx, this.cy, this.w, this.h, this.angle);
}
