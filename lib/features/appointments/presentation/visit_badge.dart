import 'package:flutter/material.dart';

import '../../../core/theme/visit_palette.dart';

/// Small tag showing whether a visit is online (video) or in-person.
class VisitBadge extends StatelessWidget {
  final bool video;

  const VisitBadge({super.key, required this.video});

  @override
  Widget build(BuildContext context) {
    final VisitPalette c = VisitPalette.of(video);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: c.soft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            video ? Icons.videocam_rounded : Icons.local_hospital_outlined,
            size: 14,
            color: c.accent,
          ),
          const SizedBox(width: 4),
          Text(
            video ? 'VIDEO' : 'IN-PERSON',
            style: TextStyle(
              color: c.accent,
              fontSize: 10.5,
              letterSpacing: 1,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
