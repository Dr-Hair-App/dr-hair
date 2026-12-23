import 'package:material_ui/material_ui.dart';

import '../storage/api_response_cache.dart';

/// Shows the age of public data retained after a failed refresh.
class PublicCacheFreshnessNotice extends StatelessWidget {
  const PublicCacheFreshnessNotice({super.key, required this.namespaces});

  final Set<String> namespaces;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, DateTime>>(
      valueListenable: ApiResponseCache.staleEntries,
      builder: (context, entries, _) {
        final dates = entries.entries
            .where((entry) => namespaces.contains(entry.key.split(':').first))
            .map((entry) => entry.value);
        if (dates.isEmpty) return const SizedBox.shrink();
        final oldest = dates.reduce((a, b) => a.isBefore(b) ? a : b).toLocal();
        final local = MaterialLocalizations.of(context);
        final date = local.formatCompactDate(oldest);
        final time = local.formatTimeOfDay(TimeOfDay.fromDateTime(oldest));
        return Semantics(
          liveRegion: true,
          child: Material(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Some content may be outdated. Last updated $date, $time.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ),
        );
      },
    );
  }
}
