import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:dr_hair/core/storage/api_response_cache.dart';
import 'package:dr_hair/core/widgets/public_cache_freshness_notice.dart';

void main() {
  tearDown(() => ApiResponseCache.staleEntries.value = {});

  testWidgets('only shows dates for the requested public cache namespaces', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PublicCacheFreshnessNotice(namespaces: {'products'}),
        ),
      ),
    );
    ApiResponseCache.staleEntries.value = {'videos:list': DateTime(2025, 1, 1)};
    await tester.pump();
    expect(find.textContaining('Last updated'), findsNothing);
    ApiResponseCache.staleEntries.value = {
      'products:list': DateTime(2025, 1, 2),
    };
    await tester.pump();
    expect(find.textContaining('Last updated'), findsOneWidget);
    ApiResponseCache.staleEntries.value = {};
    await tester.pump();
    expect(find.textContaining('Last updated'), findsNothing);
  });
}
