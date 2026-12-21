import 'package:flutter/material.dart';

import '../../core/data/concerns.dart';
import '../../core/theme/app_colors.dart';
import 'concern_doctors_page.dart';
import '../../shared/widgets/responsive.dart';

/// "Choose from top concerns": circles that lead to a list of matching doctors.
class ConcernsSection extends StatefulWidget {
  const ConcernsSection({super.key});

  @override
  State<ConcernsSection> createState() => _ConcernsSectionState();
}

class _ConcernsSectionState extends State<ConcernsSection> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;
    final List<Concern> list = _showAll ? kConcerns : kConcerns.take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Choose from top concerns',
                style: t.titleLarge?.copyWith(
                  color: AppColors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            TextButton(
              onPressed: () => setState(() => _showAll = !_showAll),
              child: Text(
                _showAll ? 'Show less' : 'See all',
                style: const TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // Fixed tile height: on a wide (web) screen 3 huge columns left a big empty gap,
        // so wide screens get 6 columns and every tile stays about 130 px tall.
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final int cols = box.maxWidth >= 700 ? 6 : 3;
            return GridView.count(
              crossAxisCount: cols,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              mainAxisSpacing: 14,
              crossAxisSpacing: 8,
              childAspectRatio: cols == 3 ? 0.82 : ((box.maxWidth - 8 * (cols - 1)) / cols) / 130,
              children: list.map((Concern c) => _tile(context, c)).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _tile(BuildContext context, Concern c) {
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        AppRoute<void>(
          builder: (_) => ConcernDoctorsPage(concern: c),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: const BoxDecoration(
              color: AppColors.creamDeep,
              shape: BoxShape.circle,
            ),
            child: Icon(c.icon, size: 32, color: AppColors.red),
          ),
          const SizedBox(height: 8),
          Text(
            c.label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}
