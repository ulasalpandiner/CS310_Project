import 'package:campus_market/services/category_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('device storage restores category for the same UID only', (
    _,
  ) async {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final firstUser = 'category-test-$stamp';
    final secondUser = 'category-other-$stamp';
    final storage = SharedPreferencesAsync();
    addTearDown(() async {
      await storage.remove(DeviceCategoryPreferences.keyFor(firstUser));
      await storage.remove(DeviceCategoryPreferences.keyFor(secondUser));
    });
    await DeviceCategoryPreferences().write(firstUser, 'Textbooks');
    await DeviceCategoryPreferences().write(secondUser, 'Electronics');
    // New service instances read the plugin's persistent storage.
    expect(await DeviceCategoryPreferences().read(firstUser), 'Textbooks');
    expect(await DeviceCategoryPreferences().read(secondUser), 'Electronics');
  });
}
