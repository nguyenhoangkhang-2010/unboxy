import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'library_store.dart';
import 'screens/shell.dart';
import 'settings.dart';
import 'ui/glass.dart';
import 'l10n.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield const LicenseEntryWithLineBreaks(['UnRAR'], _unrarLicense);
  });
  runApp(UnboxyApp(data: _open()));
}

Future<AppData> _open() async {
  final (data, _) = await (AppData.open(), GlassShader.load()).wait;
  return data;
}

/// Giấy phép UnRAR yêu cầu kèm nguyên văn đoạn này.
const _unrarLicense =
    'All copyrights to RAR and the utility UnRAR are exclusively owned by the '
    'author - Alexander Roshal.\n\n'
    'UnRAR source code may be used in any software to handle RAR archives '
    'without limitations free of charge, but cannot be used to develop RAR '
    '(WinRAR) compatible archiver and to re-create RAR compression algorithm, '
    'which is proprietary. Distribution of modified UnRAR source code in '
    'separate form or as a part of other software is permitted, provided that '
    'full text of this paragraph, starting from "UnRAR source code" words, is '
    'included in license, or in documentation if license is not available, and '
    'in source code comments of resulting package.';

class UnboxyApp extends StatefulWidget {
  const UnboxyApp({super.key, required this.data});

  final Future<AppData> data;

  @override
  State<UnboxyApp> createState() => _UnboxyAppState();
}

class _UnboxyAppState extends State<UnboxyApp> with WidgetsBindingObserver {
  Settings? _settings;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    setLanguage(AppLanguage.system);
    // Đăng ký trước FutureBuilder, nên ngôn ngữ đúng ngay từ khung hình đầu.
    widget.data.then((data) {
      if (!mounted) return;
      _settings = data.settings..addListener(_updateLanguage);
      setLanguage(data.settings.language);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _settings?.removeListener(_updateLanguage);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeLocales(List<Locale>? locales) => _updateLanguage();

  /// Đổi ngôn ngữ thì vẽ lại mọi trang đang mở, vẫn giữ nguyên vị trí.
  void _updateLanguage() {
    if (!setLanguage(_settings?.language ?? AppLanguage.system)) return;
    void rebuild(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(rebuild);
    }

    rebuild(context as Element);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: widget.data,
    builder: (context, snapshot) {
      final data = snapshot.data;
      if (data == null) {
        return _app(
          ThemeMode.system,
          snapshot.hasError
              ? Scaffold(
                  body: Center(
                    child: Text(
                      tr(
                        'Could not open the app storage.',
                        'Không mở được bộ nhớ của app.',
                      ),
                    ),
                  ),
                )
              : const _Blank(),
        );
      }
      // Nằm trên Navigator để mọi trang đều dùng được.
      return AppScope(
        data: data,
        child: ListenableBuilder(
          listenable: data.settings,
          builder: (_, _) => GlassSettings(
            enabled: data.settings.glass,
            child: _app(data.settings.themeMode, const Shell()),
          ),
        ),
      );
    },
  );

  Widget _app(ThemeMode mode, Widget home) => MaterialApp(
    title: appName,
    // Chữ có sẵn của hệ thống (Dán, Quay lại…) đi theo ngôn ngữ của app.
    locale: Locale(isVietnamese ? 'vi' : 'en'),
    supportedLocales: const [Locale('en'), Locale('vi')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: buildTheme(Brightness.light),
    darkTheme: buildTheme(Brightness.dark),
    themeMode: mode,
    scrollBehavior: const SoftScroll(),
    home: home,
  );
}

/// Nền xanh nối tiếp màn hình khởi động trong lúc mở dữ liệu.
class _Blank extends StatelessWidget {
  const _Blank();

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: StageBackground(child: SizedBox.expand()));
}
