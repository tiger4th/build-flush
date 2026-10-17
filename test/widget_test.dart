import 'package:build_flush/main.dart';
import 'package:build_flush/models/cache_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatBytes formats sizes into readable units', () {
    expect(formatBytes(0), '0 MB');
    expect(formatBytes(512 * 1024), '512 KB');
    expect(formatBytes(15 * 1024 * 1024), '15.0 MB');
    expect(formatBytes(2 * 1024 * 1024 * 1024), '2.00 GB');
  });

  testWidgets('Dashboard renders header, cache items, and footer',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BuildFlushApp(autoScanOnInit: false));

    expect(find.text('BuildFlush'), findsOneWidget);
    expect(find.text('iOS DeviceSupport（古い実機シンボルデータ）'), findsOneWidget);
    expect(find.text('推奨項目のみ選択'), findsOneWidget);
    expect(find.text('🚀 選択した項目を一括クリーンアップ'), findsOneWidget);
  });
}
