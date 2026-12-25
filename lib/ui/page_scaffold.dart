import 'dart:math';

import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'theme.dart';

/// Trang kiểu iOS: tiêu đề lớn trên nền xanh cuộn theo nội dung, nút kính nổi
/// phía trên. Cuộn qua tiêu đề thì tên trang hiện trong viên kính ở giữa.
class PageScaffold extends StatefulWidget {
  const PageScaffold({
    super.key,
    required this.title,
    required this.slivers,
    this.showBack = true,
    this.action,
    this.header,
    this.bottom,
  });

  final String title;
  final List<Widget> slivers;
  final bool showBack;
  final Widget? action;

  /// Phần thêm dưới tiêu đề, vẫn trên nền xanh.
  final Widget? header;
  final Widget? bottom;

  @override
  State<PageScaffold> createState() => _PageScaffoldState();
}

class _PageScaffoldState extends State<PageScaffold> {
  final _scroll = ScrollController();
  final _hero = GlobalKey();
  var _collapsed = false;
  var _heroGone = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    final top = MediaQuery.paddingOf(context).top;
    final hero = _hero.currentContext?.size?.height ?? 0;
    final collapsed = _scroll.offset > (widget.showBack ? 66 : 26);
    final gone = _scroll.offset > hero - top;
    if (collapsed != _collapsed || gone != _heroGone) {
      setState(() {
        _collapsed = collapsed;
        _heroGone = gone;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final dark = Palette.isDark(context);
    return AnnotatedRegion(
      value: _heroGone && !dark
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
      child: Scaffold(
        extendBody: true,
        bottomNavigationBar: widget.bottom,
        body: Builder(
          builder: (context) => Stack(
            children: [
              // Kéo quá đầu trang thì vùng xanh giãn theo.
              ListenableBuilder(
                listenable: _scroll,
                builder: (_, _) => SizedBox(
                  width: double.infinity,
                  height: _scroll.hasClients ? max(0, -_scroll.offset) : 0,
                  child: ColoredBox(
                    color: dark
                        ? const Color(0xFF0D5B54)
                        : const Color(0xFF138A80),
                  ),
                ),
              ),
              CustomScrollView(
                controller: _scroll,
                slivers: [
                  SliverToBoxAdapter(child: _heroPanel(context, top)),
                  ...widget.slivers,
                  SliverPadding(
                    padding: EdgeInsets.only(
                      bottom: MediaQuery.paddingOf(context).bottom + 24,
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedOpacity(
                  duration: motion(context, 200),
                  opacity: _collapsed ? 1 : 0,
                  child: EdgeFade(
                    top: true,
                    height: top + 84,
                    color: _heroGone
                        ? Palette.page(context)
                        : dark
                        ? const Color(0xFF0B4F49)
                        : const Color(0xFF127E75),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: EdgeFade(
                  top: false,
                  height: MediaQuery.paddingOf(context).bottom + 26,
                  color: Palette.page(context),
                ),
              ),
              Positioned(
                top: top + 6,
                left: 14,
                right: 14,
                height: GlassButton.size,
                child: _topBar(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heroPanel(BuildContext context, double top) => ClipRSuperellipse(
    key: _hero,
    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
    child: StageBackground(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          top + (widget.showBack ? 62 : 8),
          20,
          22,
        ),
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Colors.white),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.only(right: widget.showBack ? 0 : 56),
                child: Semantics(
                  header: true,
                  child: Text(
                    widget.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineLarge!.copyWith(
                      color: Colors.white,
                      fontSize: 33,
                      height: 1.25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              if (widget.header case final header?) ...[
                const SizedBox(height: 12),
                header,
              ],
            ],
          ),
        ),
      ),
    ),
  );

  Widget _topBar(BuildContext context) => Row(
    children: [
      SizedBox(
        width: GlassButton.size,
        child: widget.showBack ? const GlassBack() : null,
      ),
      Expanded(
        child: Center(
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: AnimatedSwitcher(
                duration: motion(context, 200),
                child: _collapsed
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Glass(
                          radius: 19,
                          blur: 7,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(
                                fontSize: 16,
                                height: 1.3,
                                fontWeight: FontWeight.w700,
                                color: glassForeground(context),
                              ),
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
      SizedBox(width: GlassButton.size, child: widget.action),
    ],
  );
}

/// Tiêu đề nhỏ phía trên một thẻ.
class GroupTitle extends StatelessWidget {
  const GroupTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 22, 32, 8),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleMedium!.copyWith(fontSize: 17),
      ),
    ),
  );
}

const groupMargin = EdgeInsets.symmetric(horizontal: 16);

ShapeDecoration groupDecoration(BuildContext context) =>
    ShapeDecoration(color: Palette.card(context), shape: smoothShape(28));

/// Thẻ bo góc chứa vài dòng, cách nhau bằng vạch mảnh thụt vào.
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: groupMargin,
    child: ClipRSuperellipse(
      borderRadius: BorderRadius.circular(28),
      child: Material(
        color: Palette.card(context),
        child: Column(
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const RowDivider(),
              child,
            ],
          ],
        ),
      ),
    ),
  );
}

class RowDivider extends StatelessWidget {
  const RowDivider({super.key, this.indent = 72});

  final double indent;

  @override
  Widget build(BuildContext context) => Divider(
    height: 0.6,
    thickness: 0.6,
    indent: indent,
    color: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: 0.7),
  );
}

/// Icon trắng trên miếng vuông màu, đứng đầu một dòng.
class IconTile extends StatelessWidget {
  const IconTile(this.icon, this.color, {super.key});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    decoration: ShapeDecoration(
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(color, Colors.white, 0.16)!, color],
      ),
      shape: smoothShape(12),
    ),
    child: Icon(icon, color: Colors.white, size: 22),
  );
}

/// Mũi tên cuối dòng dẫn sang trang khác.
class RowChevron extends StatelessWidget {
  const RowChevron({super.key});

  @override
  Widget build(BuildContext context) => Icon(
    CupertinoIcons.chevron_forward,
    size: 18,
    color: Palette.secondaryText(context).withValues(alpha: 0.6),
  );
}
