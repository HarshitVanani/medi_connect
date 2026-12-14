import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/lab_reader.dart';
import '../data/lab_reference.dart';
import '../data/lab_value.dart';
import '../data/medical_report.dart';
import 'lab_results_view.dart';

/// Doctor: the app reads the report's values, the doctor checks and fixes
/// them against the pages, then approves. Returns the approved values.
class LabEditPage extends StatefulWidget {
  final MedicalReport report;
  final List<Uint8List> pages;

  const LabEditPage({super.key, required this.report, required this.pages});

  @override
  State<LabEditPage> createState() => _LabEditPageState();
}

class _LabEditPageState extends State<LabEditPage> {
  final List<LabValue> _rows = <LabValue>[];
  bool _reading = false;
  String _progress = '';
  String? _error;
  int _rowKeySeed = 0;
  final List<int> _rowKeys = <int>[];

  @override
  void initState() {
    super.initState();
    if (widget.report.hasLabValues) {
      for (final LabValue v in widget.report.labValues) {
        _addRow(v.copy());
      }
    } else {
      _read();
    }
  }

  void _addRow(LabValue v) {
    _rows.add(v);
    _rowKeys.add(_rowKeySeed++);
  }

  Future<bool> _isFemale() async {
    if (widget.report.appointmentId.isEmpty) return false;
    try {
      final DocumentSnapshot<Map<String, dynamic>> d = await FirebaseFirestore.instance
          .collection('appointments')
          .doc(widget.report.appointmentId)
          .get();
      return ((d.data()?['patientSex'] as String?) ?? '').toLowerCase() == 'female';
    } catch (_) {
      return false;
    }
  }

  Future<void> _read() async {
    if (!LabReader.supported) {
      setState(() => _error = 'Automatic reading works in the MediConnect Android app. '
          'Here on the web you can add the values by hand below.');
      return;
    }
    setState(() {
      _reading = true;
      _error = null;
      _progress = 'Reading page 1 of ${widget.pages.length}…';
    });
    try {
      final bool female = await _isFemale();
      final List<LabValue> found = await LabReader.read(
        widget.pages,
        female: female,
        onProgress: (int done, int total) {
          if (mounted && done < total) {
            setState(() => _progress = 'Reading page ${done + 1} of $total…');
          }
        },
      );
      if (!mounted) return;
      setState(() {
        _rows.clear();
        _rowKeys.clear();
        for (final LabValue v in found) {
          _addRow(v);
        }
        _reading = false;
        if (found.isEmpty) {
          _error = 'No test values were found. The photo may be blurred or tilted, '
              'or this report has no table of values. You can add values by hand.';
        }
      });
    } catch (e) {
      debugPrint('MEDICONNECT ERROR (lab reading): $e');
      if (!mounted) return;
      setState(() {
        _reading = false;
        _error = 'Could not read the report on this phone. $e';
      });
    }
  }

  void _viewPage(int i) {
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                maxScale: 6,
                child: Center(child: Image.memory(widget.pages[i])),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.white24),
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _approve() {
    final List<LabValue> ok = _rows
        .where((LabValue v) => v.name.trim().isNotEmpty && v.value != null)
        .map((LabValue v) => v..name = v.name.trim())
        .toList();
    if (ok.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least one test with a value.')),
      );
      return;
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(ok);
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final int off = _rows.where((LabValue v) => LabStatus.isAbnormal(v.status)).length;
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        surfaceTintColor: AppColors.white,
        title: const Text('Verify lab values'),
        actions: [
          if (!_reading)
            IconButton(
              tooltip: 'Read again',
              onPressed: _read,
              icon: const Icon(Icons.refresh_rounded),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Report pages to compare against
            SizedBox(
              height: 96,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                scrollDirection: Axis.horizontal,
                itemCount: widget.pages.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, int i) => InkWell(
                  onTap: () => _viewPage(i),
                  borderRadius: BorderRadius.circular(8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Stack(
                      children: [
                        Image.memory(widget.pages[i], width: 64, height: 84, fit: BoxFit.cover),
                        Positioned(
                          right: 3,
                          bottom: 3,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: const Color(0xCC2A1F1D),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Icon(Icons.zoom_in_rounded, size: 14, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _reading
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(color: AppColors.red),
                          const SizedBox(height: 14),
                          Text(_progress, style: const TextStyle(color: AppColors.inkMuted)),
                        ],
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.creamDeep,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Text(
                            _error ??
                                'The app found ${_rows.length} values ($off outside the normal '
                                    'range). Tap a page above to zoom in and check each value. '
                                    'Fix any mistake, delete wrong lines, then approve.',
                            style: t.bodySmall?.copyWith(color: AppColors.ink, height: 1.4),
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (int i = 0; i < _rows.length; i++)
                          _EditRow(
                            key: ValueKey<int>(_rowKeys[i]),
                            value: _rows[i],
                            onChanged: () => setState(() {}),
                            onDelete: () => setState(() {
                              _rows.removeAt(i);
                              _rowKeys.removeAt(i);
                            }),
                          ),
                        TextButton.icon(
                          onPressed: () => setState(
                            () => _addRow(LabValue(name: '', value: null)),
                          ),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add a value'),
                          style: TextButton.styleFrom(foregroundColor: AppColors.red),
                        ),
                      ],
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
              child: FilledButton.icon(
                onPressed: _reading ? null : _approve,
                icon: const Icon(Icons.verified_outlined),
                label: const Text('Approve values'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.red,
                  foregroundColor: AppColors.onRed,
                  disabledBackgroundColor: AppColors.redDisabled,
                  shape: const StadiumBorder(),
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One editable value: name, result, unit, normal range; status updates live.
class _EditRow extends StatefulWidget {
  final LabValue value;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  const _EditRow({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onDelete,
  });

  @override
  State<_EditRow> createState() => _EditRowState();
}

class _EditRowState extends State<_EditRow> {
  late final TextEditingController _name = TextEditingController(text: widget.value.name);
  late final TextEditingController _val = TextEditingController(text: widget.value.valueText);
  late final TextEditingController _unit = TextEditingController(text: widget.value.unit);
  late final TextEditingController _lo = TextEditingController(text: LabValue.fmt(widget.value.low));
  late final TextEditingController _hi = TextEditingController(text: LabValue.fmt(widget.value.high));

  @override
  void dispose() {
    _name.dispose();
    _val.dispose();
    _unit.dispose();
    _lo.dispose();
    _hi.dispose();
    super.dispose();
  }

  static double? _num(String s) => double.tryParse(s.trim().replaceAll(',', ''));

  void _changed() {
    final LabValue v = widget.value;
    v.name = _name.text;
    v.value = _num(_val.text);
    v.unit = _unit.text.trim();
    final double? lo = _num(_lo.text), hi = _num(_hi.text);
    if (lo != v.low || hi != v.high) v.rangeFromReport = true; // doctor set it
    v.low = lo;
    v.high = hi;
    final LabTest? t = LabReference.find(v.name);
    v.key = t?.key ?? '';
    widget.onChanged();
  }

  InputDecoration _dec(String label) => InputDecoration(
        labelText: label,
        isDense: true,
        filled: true,
        fillColor: AppColors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      );

  @override
  Widget build(BuildContext context) {
    final String s = widget.value.status;
    final Color c = labStatusColor(s);
    const TextInputType numKb = TextInputType.numberWithOptions(decimal: true);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border(left: BorderSide(color: c, width: 4)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _name,
                  onChanged: (_) => _changed(),
                  textCapitalization: TextCapitalization.words,
                  decoration: _dec('Test'),
                ),
              ),
              IconButton(
                tooltip: 'Delete line',
                onPressed: widget.onDelete,
                icon: const Icon(Icons.close_rounded, color: AppColors.inkMuted),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _val,
                    onChanged: (_) => _changed(),
                    keyboardType: numKb,
                    style: TextStyle(color: c, fontWeight: FontWeight.w700),
                    decoration: _dec('Result'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _unit,
                    onChanged: (_) => _changed(),
                    decoration: _dec('Unit'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _lo,
                    onChanged: (_) => _changed(),
                    keyboardType: numKb,
                    decoration: _dec('Min'),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _hi,
                    onChanged: (_) => _changed(),
                    keyboardType: numKb,
                    decoration: _dec('Max'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                Icon(labStatusIcon(s), size: 16, color: c),
                const SizedBox(width: 4),
                Text(
                  s == LabStatus.unknown
                      ? 'No range: add Min and/or Max'
                      : s.replaceAll('_', ' ').toUpperCase(),
                  style: TextStyle(color: c, fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                if (!widget.value.rangeFromReport && widget.value.hasRange)
                  const Text(
                    'app range',
                    style: TextStyle(fontSize: 11, color: AppColors.inkMuted),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
