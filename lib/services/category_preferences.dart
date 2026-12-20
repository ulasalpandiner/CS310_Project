import 'package:shared_preferences/shared_preferences.dart';

abstract class CategoryPreferences {
  Future<String?> read(String userId);
  Future<void> write(String userId, String category);
}

class DeviceCategoryPreferences implements CategoryPreferences {
  DeviceCategoryPreferences({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;
  static String keyFor(String userId) =>
      'campus_market.selected_category.$userId';

  @override
  Future<String?> read(String userId) => _preferences.getString(keyFor(userId));

  @override
  Future<void> write(String userId, String category) =>
      _preferences.setString(keyFor(userId), category);
}
