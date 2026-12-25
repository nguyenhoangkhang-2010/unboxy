import 'dart:ui';

/// Tên app, giống nhau ở mọi ngôn ngữ.
const appName = 'Unboxy';

/// Lựa chọn ngôn ngữ trong Cài đặt.
enum AppLanguage {
  system(''),
  english('English'),
  vietnamese('Tiếng Việt');

  const AppLanguage(this.ownName);

  /// Tên ngôn ngữ bằng chính ngôn ngữ đó.
  final String ownName;
}

var _vietnamese = false;

bool get isVietnamese => _vietnamese;

/// Trả về true nếu chữ trên màn hình phải đổi.
bool setLanguage(AppLanguage language) {
  final before = _vietnamese;
  _vietnamese = switch (language) {
    AppLanguage.system =>
      PlatformDispatcher.instance.locale.languageCode == 'vi',
    AppLanguage.english => false,
    AppLanguage.vietnamese => true,
  };
  return before != _vietnamese;
}

/// Câu tiếng Anh hoặc tiếng Việt, theo ngôn ngữ đang dùng.
String tr(String english, String vietnamese) =>
    _vietnamese ? vietnamese : english;

/// "1 file", "2 files".
String plural(int count, String noun) =>
    count == 1 ? '1 $noun' : '$count ${noun}s';
