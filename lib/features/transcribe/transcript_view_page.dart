import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/date_utils.dart';
import '../../shared/widgets/app_background.dart';
import '../../shared/widgets/app_card.dart';
import 'transcript_model.dart';

/// Read-only view of a saved transcript.
class TranscriptViewPage extends StatelessWidget {
  final Transcript transcript;

  const TranscriptViewPage({super.key, required this.transcript});

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final Transcript tr = transcript;

    return Scaffold(
      body: AppBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 24, 0),
                child: Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: AppColors.ink),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tr.doctorName,
                              style: t.titleMedium?.copyWith(
                                  color: AppColors.ink,
                                  fontWeight: FontWeight.w600)),
                          Text(
                              '${tr.doctorSpeciality} · ${prettyDate(tr.date)}',
                              style: t.bodySmall
                                  ?.copyWith(color: AppColors.inkMuted)),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () async {
                        await Clipboard.setData(
                            ClipboardData(text: tr.text));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Copied to clipboard')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy_rounded,
                          color: AppColors.navIcon),
                      tooltip: 'Copy',
                    ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.line),
              if (tr.savedAt != null)
                Padding(
                  padding:
                      const EdgeInsets.fromLTRB(24, 10, 24, 0),
                  child: Row(
                    children: [
                      const Icon(Icons.access_time_rounded,
                          size: 14, color: AppColors.navIcon),
                      const SizedBox(width: 6),
                      Text(
                        'Saved on ${prettyDate(tr.savedAt!.toIso8601String().substring(0, 10))}',
                        style: t.bodySmall
                            ?.copyWith(color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  child: AppCard(
                    child: SelectableText(
                      tr.text,
                      style: t.bodyMedium?.copyWith(
                          color: AppColors.ink, height: 1.6),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
