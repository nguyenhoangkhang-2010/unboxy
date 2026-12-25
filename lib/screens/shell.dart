import 'package:flutter/material.dart';

import '../ui/nav_bar.dart';
import '../ui/theme.dart';
import 'home_screen.dart';
import 'library_screen.dart';
import '../l10n.dart';
import 'settings_screen.dart';

/// Khung chính: ba trang và thanh điều hướng ở đáy.
class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  var _index = 0;

  void _show(int index) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // Nút lùi đưa về Trang chủ trước khi thoát app.
    canPop: _index == 0,
    onPopInvokedWithResult: (popped, _) {
      if (!popped) _show(0);
    },
    child: Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          _page(0, HomeScreen(onShowLibrary: () => _show(1))),
          _page(1, LibraryScreen(onPickFile: () => _show(0))),
          _page(2, const SettingsScreen()),
        ],
      ),
      bottomNavigationBar: NavBar(
        index: _index,
        onSelected: _show,
        items: [
          (NavGlyph.box, tr('Home', 'Trang chủ')),
          (NavGlyph.folder, tr('Library', 'Thư viện')),
          (NavGlyph.gear, tr('Settings', 'Cài đặt')),
        ],
      ),
    ),
  );

  /// Cả ba trang luôn sống để giữ vị trí cuộn; chỉ trang đang chọn hiện ra.
  Widget _page(int index, Widget child) {
    final selected = index == _index;
    return Positioned.fill(
      child: IgnorePointer(
        ignoring: !selected,
        child: ExcludeSemantics(
          excluding: !selected,
          child: HeroMode(
            enabled: selected,
            child: AnimatedSlide(
              // Trang cũ biến mất ngay để hai trang không chồng mờ lên nhau.
              duration: motion(context, selected ? 260 : 0),
              curve: Curves.easeOutCubic,
              offset: Offset((index - _index).sign * 0.06, 0),
              child: AnimatedOpacity(
                duration: motion(context, selected ? 200 : 0),
                opacity: selected ? 1 : 0,
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
