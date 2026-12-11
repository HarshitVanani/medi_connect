import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import 'xray_result.dart';

/// Runs the two X-ray models on the phone (offline):
/// 1. chest_gate: is this a chest X-ray?  2. chest_findings: 9 findings + heatmaps.
class XrayAi {
  XrayAi._();
  static final XrayAi instance = XrayAi._();

  static const String _dir = 'assets/models';
  static const int _size = 224;

  /// The app only treats an image as a chest X-ray when the gate is this sure.
  static const double minChestConfidence = 0.90;

  Interpreter? _gate;
  Interpreter? _findings;
  Map<String, dynamic> _gateMeta = <String, dynamic>{};
  Map<String, dynamic> _findMeta = <String, dynamic>{};

  Future<void> _load() async {
    if (_gate != null && _findings != null) return;
    final InterpreterOptions opt = InterpreterOptions()..threads = 4;
    _gate = await Interpreter.fromAsset('$_dir/chest_gate.tflite', options: opt);
    _findings = await Interpreter.fromAsset('$_dir/chest_findings.tflite', options: opt);
    _gateMeta = json.decode(await rootBundle.loadString('$_dir/chest_gate.json')) as Map<String, dynamic>;
    _findMeta = json.decode(await rootBundle.loadString('$_dir/chest_findings.json')) as Map<String, dynamic>;
  }

  /// Reads one X-ray image (JPEG/PNG bytes).
  Future<XrayAiResult> analyze(Uint8List imageBytes, {int page = 0}) async {
    await _load();
    final _Prepared prep = await compute(_prepare, imageBytes);

    // 1 · Gate
    final List<String> classes =
        ((_gateMeta['classes'] as List<dynamic>?) ?? <dynamic>['chest_xray', 'other_xray', 'not_xray'])
            .cast<String>();
    final List<List<double>> gateOut = <List<double>>[List<double>.filled(classes.length, 0)];
    _gate!.run(prep.rgb.buffer.asUint8List(), gateOut);
    final List<double> gp = gateOut[0];
    int best = 0;
    for (int i = 1; i < gp.length; i++) {
      if (gp[i] > gp[best]) best = i;
    }
    final double pChest = gp[classes.indexOf('chest_xray').clamp(0, gp.length - 1)];
    final double thr = math.max(
        minChestConfidence, (_gateMeta['accept_threshold'] as num?)?.toDouble() ?? 0.5);
    if (pChest < thr) {
      final String verdict = classes[best] == 'chest_xray' ? 'uncertain' : classes[best];
      return XrayAiResult(verdict: verdict, pChest: pChest, findings: const <XrayFinding>[], page: page);
    }

    // 2 · Findings (pick the outputs by SHAPE: the converter swapped their names)
    final List<String> keys = (_findMeta['findings'] as List<dynamic>).cast<String>();
    final int k = keys.length;
    final List<Tensor> outs = _findings!.getOutputTensors();
    final Map<int, Object> buffers = <int, Object>{};
    for (int i = 0; i < outs.length; i++) {
      buffers[i] = _zeros(outs[i].shape);
    }
    _findings!.runForMultipleInputs(<Object>[prep.gray.buffer.asUint8List()], buffers);

    List<double> probs = const <double>[];
    List<double> camsFlat = const <double>[];
    List<int> camShape = const <int>[];
    for (int i = 0; i < outs.length; i++) {
      final List<double> flat = _flatten(buffers[i]!);
      if (flat.length == k) {
        probs = flat;
      } else {
        camsFlat = flat;
        camShape = outs[i].shape;
      }
    }
    final Map<String, dynamic> bands = (_findMeta['bands'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final bool channelsLast = camShape.length == 4 && camShape[3] == k; // [1,7,7,9] vs [1,9,7,7]
    final List<XrayFinding> findings = <XrayFinding>[];
    // TB is not shown: it failed the external test (Montgomery County, AUROC 0.65), so it
    // cannot be trusted on new hospitals' X-rays. The model still has the output.
    const Set<String> hidden = <String>{'tb'};
    for (int f = 0; f < k; f++) {
      if (hidden.contains(keys[f])) continue;
      final Map<String, dynamic> b = (bands[keys[f]] as Map<String, dynamic>?) ?? <String, dynamic>{};
      final double low = (b['low'] as num?)?.toDouble() ?? 0.5;
      final double high = (b['high'] as num?)?.toDouble() ?? 0.5;
      final double p = probs[f];
      String band = p >= high ? XrayBand.likely : (p < low ? XrayBand.unlikely : XrayBand.unsure);
      if (keys[f] == 'tb' && band == XrayBand.likely) band = XrayBand.unsure; // experimental: never "Likely"
      final List<double> cam = <double>[];
      if (camsFlat.length == k * 49) {
        for (int y = 0; y < 7; y++) {
          for (int x = 0; x < 7; x++) {
            cam.add(channelsLast ? camsFlat[(y * 7 + x) * k + f] : camsFlat[f * 49 + y * 7 + x]);
          }
        }
      }
      findings.add(XrayFinding(key: keys[f], p: p, band: band, cam: cam));
    }
    return XrayAiResult(verdict: 'chest', pChest: pChest, findings: findings, page: page);
  }

  static Object _zeros(List<int> shape) {
    if (shape.length == 1) return List<double>.filled(shape[0], 0);
    return List<Object>.generate(shape[0], (_) => _zeros(shape.sublist(1)));
  }

  static List<double> _flatten(Object o) {
    final List<double> out = <double>[];
    void walk(Object e) {
      if (e is num) {
        out.add(e.toDouble());
      } else if (e is List) {
        for (final Object? x in e) {
          if (x != null) walk(x);
        }
      }
    }
    walk(o);
    return out;
  }
}

class _Prepared {
  final Float32List rgb; // 224 × 224 × 3, 0-255
  final Float32List gray; // 224 × 224, 0-255

  _Prepared(this.rgb, this.gray);
}

/// Same steps as in training: centre square → 224 × 224 (area resize).
_Prepared _prepare(Uint8List bytes) {
  img.Image? im = img.decodeImage(bytes);
  if (im == null) throw Exception('Could not read this image.');
  im = img.bakeOrientation(im);
  if (im.numChannels < 3) im = im.convert(numChannels: 3);
  final int s = math.min(im.width, im.height);
  im = img.copyCrop(im, x: (im.width - s) ~/ 2, y: (im.height - s) ~/ 2, width: s, height: s);
  im = img.copyResize(im, width: XrayAi._size, height: XrayAi._size, interpolation: img.Interpolation.average);
  final Float32List rgb = Float32List(XrayAi._size * XrayAi._size * 3);
  final Float32List gray = Float32List(XrayAi._size * XrayAi._size);
  int i = 0, g = 0;
  for (int y = 0; y < XrayAi._size; y++) {
    for (int x = 0; x < XrayAi._size; x++) {
      final img.Pixel p = im.getPixel(x, y);
      final double r = p.r.toDouble(), gg = p.g.toDouble(), b = p.b.toDouble();
      rgb[i++] = r;
      rgb[i++] = gg;
      rgb[i++] = b;
      gray[g++] = (0.299 * r + 0.587 * gg + 0.114 * b).roundToDouble();
    }
  }
  return _Prepared(rgb, gray);
}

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
