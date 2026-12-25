import 'package:flutter/cupertino.dart' show CupertinoActivityIndicator;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../ui/page_scaffold.dart';
import '../ui/theme.dart';
import '../l10n.dart';
import 'settings_screen.dart';

typedef _Package = ({String name, List<LicenseEntry> entries});

/// Phần mềm nguồn mở có trong app.
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  /// Những phần làm nên việc chính của app, đưa lên đầu.
  static Map<String, String> get _main => {
    'UnRAR': tr(
      'Reads RAR, by Alexander Roshal',
      'Đọc RAR, của Alexander Roshal',
    ),
    'koni_archive': tr('Reads ZIP, 7z and TAR', 'Đọc ZIP, 7z và TAR'),
    'flutter': tr('User interface framework', 'Khung giao diện'),
  };

  List<_Package>? _packages;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final byName = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final name in entry.packages) {
        (byName[name] ??= []).add(entry);
      }
    }
    final names = byName.keys.toList()
      ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    if (!mounted) return;
    setState(
      () => _packages = [
        for (final name in names) (name: name, entries: byName[name]!),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final packages = _packages;
    return PageScaffold(
      title: tr('Licenses', 'Giấy phép'),
      header: Text(
        packages == null
            ? tr(
                'Unboxy is built with open source software.',
                'Unboxy được làm từ nhiều phần mềm nguồn mở.',
              )
            : tr(
                'Unboxy is built with ${packages.length} open source packages. Tap one to read its license.',
                'Unboxy được làm từ ${packages.length} phần mềm nguồn mở. '
                    'Chạm vào từng cái để đọc giấy phép.',
              ),
        style: const TextStyle(fontSize: 16, height: 1.4),
      ),
      slivers: [
        if (packages == null)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(48),
              child: CupertinoActivityIndicator(radius: 14),
            ),
          )
        else ...[
          _group(tr('Main parts', 'Phần chính'), [
            for (final name in _main.keys)
              for (final package in packages)
                if (package.name == name) package,
          ]),
          _group(tr('Other parts', 'Các phần khác'), [
            for (final package in packages)
              if (!_main.containsKey(package.name)) package,
          ]),
        ],
      ],
    );
  }

  Widget _group(String title, List<_Package> packages) => SliverMainAxisGroup(
    slivers: [
      SliverToBoxAdapter(child: GroupTitle(title)),
      SliverPadding(
        padding: groupMargin,
        sliver: DecoratedSliver(
          decoration: groupDecoration(context),
          sliver: SliverPadding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            sliver: SliverList.separated(
              itemCount: packages.length,
              separatorBuilder: (_, _) => const RowDivider(indent: 20),
              itemBuilder: (_, index) => _row(packages[index]),
            ),
          ),
        ),
      ),
    ],
  );

  Widget _row(_Package package) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
    title: Text(
      package.name,
      style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600),
    ),
    subtitle: Text(
      _main[package.name] ??
          tr(
            plural(package.entries.length, 'license'),
            '${package.entries.length} giấy phép',
          ),
      style: TextStyle(color: Palette.secondaryText(context)),
    ),
    trailing: const RowChevron(),
    onTap: () => openPage(context, _LicenseText(package)),
  );
}

class _LicenseText extends StatelessWidget {
  const _LicenseText(this.package);

  final _Package package;

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: package.name,
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.only(top: 18),
        sliver: SliverList.separated(
          itemCount: package.entries.length,
          separatorBuilder: (_, _) => const SizedBox(height: 14),
          itemBuilder: (_, index) => GroupCard(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final part in package.entries[index].paragraphs)
                      Padding(
                        padding: EdgeInsets.only(
                          bottom: 10,
                          left: part.indent > 0 ? 14.0 * part.indent : 0,
                        ),
                        child: Text(
                          part.text,
                          style: const TextStyle(fontSize: 14, height: 1.45),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  );
}
