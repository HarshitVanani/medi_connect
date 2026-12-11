import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/app_card.dart';

class _Source {
  final String name;
  final String blurb;
  final String url;
  final IconData icon;
  const _Source(this.name, this.blurb, this.url, this.icon);
}

const List<_Source> _sources = [
  _Source('WHO News', 'Global health announcements and outbreak updates.',
      'https://www.who.int/news', Icons.public_rounded),
  _Source('Ministry of Health (India)', 'Government health updates and advisories.',
      'https://www.mohfw.gov.in', Icons.account_balance_rounded),
  _Source('ICMR', 'Indian Council of Medical Research news and guidelines.',
      'https://www.icmr.gov.in', Icons.biotech_rounded),
  _Source('NIH News Releases', 'Research findings from the US National Institutes of Health.',
      'https://www.nih.gov/news-events/news-releases', Icons.science_rounded),
  _Source('The Lancet', 'Latest clinical research and commentary.',
      'https://www.thelancet.com', Icons.menu_book_rounded),
  _Source('NEJM', 'New England Journal of Medicine articles.',
      'https://www.nejm.org', Icons.article_rounded),
  _Source('Medscape', 'Clinical news and drug alerts for doctors.',
      'https://www.medscape.com', Icons.local_hospital_rounded),
];

/// Health news hub: opens trusted medical sources in the browser.
class NewsPage extends StatelessWidget {
  const NewsPage({super.key});

  Future<void> _open(BuildContext context, String url) async {
    bool ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the link.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme t = Theme.of(context).textTheme;

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 130),
        children: [
          Text('News',
              style: t.displaySmall?.copyWith(
                  color: AppColors.ink, fontWeight: FontWeight.w300, height: 1.1)),
          const SizedBox(height: 6),
          Text(
            'Stay current with trusted medical sources. Tap one to read the latest.',
            style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
          ),
          const SizedBox(height: 18),
          for (final _Source s in _sources)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () => _open(context, s.url),
                child: AppCard(
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: const BoxDecoration(
                          color: AppColors.creamDeep,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(s.icon, color: AppColors.red),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(s.name,
                                style: t.titleSmall?.copyWith(
                                    color: AppColors.ink, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(s.blurb,
                                style: t.bodySmall?.copyWith(color: AppColors.inkMuted)),
                          ],
                        ),
                      ),
                      const Icon(Icons.open_in_new_rounded,
                          size: 18, color: AppColors.navIcon),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
