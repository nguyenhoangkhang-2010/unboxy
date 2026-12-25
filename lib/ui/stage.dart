import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'box_view.dart';
import 'glass.dart';
import 'theme.dart';

/// Màn hình có vùng xanh chứa chiếc hộp ở trên, danh sách ở giữa và nút chính
/// ở dưới. Khi [expanded], vùng xanh phủ kín màn hình.
class StageScaffold extends StatelessWidget {
  const StageScaffold({
    super.key,
    required this.title,
    required this.mood,
    required this.expanded,
    required this.compactInfo,
    required this.expandedInfo,
    required this.body,
    this.showBack = false,
    this.action,
    this.button,
    this.onBoxTap,
  });

  final String title;
  final BoxMood mood;
  final bool expanded;

  /// Hiện cạnh hộp khi vùng xanh thu gọn.
  final Widget compactInfo;

  /// Hiện dưới hộp khi vùng xanh phủ kín.
  final Widget expandedInfo;
  final Widget body;
  final bool showBack;
  final Widget? action;
  final Widget? button;
  final VoidCallback? onBoxTap;

  @override
  Widget build(BuildContext context) {
    final stage = Palette.stage(context);
    final surface = Palette.page(context);
    final duration = motion(context, 480);
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light.copyWith(
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: expanded ? stage : surface,
        extendBody: true,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final bottom = MediaQuery.paddingOf(context).bottom;
            final height = constraints.maxHeight;
            final top = MediaQuery.paddingOf(context).top;
            final compact = min(208 + top, height * 0.5);
            return Stack(
              children: [
                Column(
                  children: [
                    AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeInOutCubic,
                      height: expanded ? height : compact,
                      width: double.infinity,
                      clipBehavior: Clip.hardEdge,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(expanded ? 0 : 36),
                        ),
                      ),
                      child: StageBackground(
                        child: _stage(
                          context,
                          Size(
                            constraints.maxWidth,
                            expanded ? height : compact,
                          ),
                          top,
                          expanded ? bottom : 0,
                          duration,
                        ),
                      ),
                    ),
                    Expanded(
                      child: ColoredBox(
                        color: expanded ? Colors.transparent : surface,
                        child: Material(
                          type: MaterialType.transparency,
                          child: body,
                        ),
                      ),
                    ),
                  ],
                ),
                if (!expanded)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: EdgeFade(
                      top: false,
                      height: bottom + 26,
                      color: surface,
                    ),
                  ),
              ],
            );
          },
        ),
        bottomNavigationBar: button == null
            ? null
            : BottomAction(child: button!),
      ),
    );
  }

  Widget _stage(
    BuildContext context,
    Size size,
    double top,
    double bottom,
    Duration time,
  ) {
    const barHeight = 60.0;
    final boxSize = expanded
        ? min(size.width * 0.62, (size.height - bottom) * 0.4)
        : min(148.0, size.height - top - barHeight + 8);
    final boxLeft = expanded
        ? (size.width - boxSize) / 2
        : size.width - boxSize - 14;
    final boxTop = expanded
        ? top + barHeight + (size.height - top - barHeight) * 0.08
        : size.height - boxSize - 6;
    final infoTop = boxTop + boxSize + 20;
    final text = Theme.of(context).textTheme;

    return DefaultTextStyle(
      style: text.bodyLarge!.copyWith(color: Colors.white),
      child: Stack(
        children: [
          Positioned(
            top: top,
            left: 0,
            right: 0,
            height: barHeight,
            child: IconTheme(
              data: const IconThemeData(color: Colors.white),
              child: Row(
                children: [
                  SizedBox(width: showBack ? 14 : 20),
                  if (showBack) ...[
                    const GlassBack(),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.headlineMedium!.copyWith(
                        color: Colors.white,
                        fontSize: showBack ? 23 : 31,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  action ?? const SizedBox(width: 20),
                ],
              ),
            ),
          ),
          Positioned(
            left: 20,
            top: top + barHeight,
            bottom: 20,
            right: expanded ? 20 : boxSize + 24,
            child: _fade(
              time,
              visible: !expanded,
              child: Align(alignment: Alignment.bottomLeft, child: compactInfo),
            ),
          ),
          if (size.height - bottom - infoTop > 40)
            Positioned(
              left: 28,
              right: 28,
              top: infoTop,
              height: size.height - bottom - infoTop,
              child: _fade(
                time,
                visible: expanded,
                child: SingleChildScrollView(child: expandedInfo),
              ),
            ),
          AnimatedPositioned(
            duration: time,
            curve: Curves.easeInOutCubic,
            left: boxLeft,
            top: boxTop,
            width: boxSize,
            height: boxSize,
            child: ExcludeSemantics(
              child: GestureDetector(
                onTap: onBoxTap,
                child: Hero(
                  tag: 'box',
                  child: BoxView(mood: mood),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fade(Duration time, {required bool visible, required Widget child}) =>
      IgnorePointer(
        ignoring: !visible,
        child: ExcludeSemantics(
          excluding: !visible,
          child: AnimatedOpacity(
            duration: time * 0.6,
            opacity: visible ? 1 : 0,
            child: child,
          ),
        ),
      );
}

/// Con số chính và dòng giải thích trong vùng xanh thu gọn.
class StageInfo extends StatelessWidget {
  const StageInfo({super.key, required this.main, this.detail = ''});

  final String main;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.bottomLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            main,
            style: text.headlineMedium!.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (detail.isNotEmpty)
            Text(detail, style: text.bodyLarge!.copyWith(color: Palette.paper)),
        ],
      ),
    );
  }
}
