import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unboxy/l10n.dart';
import 'package:unboxy/screens/privacy_screen.dart';

void main() {
  testWidgets('chính sách riêng tư hiện trong app', (tester) async {
    setLanguage(AppLanguage.vietnamese);
    await tester.pumpWidget(const MaterialApp(home: PrivacyScreen()));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 200)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tóm tắt'), findsOneWidget);
    expect(find.textContaining('không thu thập'), findsOneWidget);
  });

  test('hai bản chính sách có cùng số mục và số đoạn', () {
    List<bool> shape(String language) => [
      for (final block in File(
        'assets/privacy_$language.txt',
      ).readAsStringSync().trim().split(RegExp(r'\r?\n\r?\n')))
        block.startsWith('## '),
    ];
    expect(shape('en'), shape('vi'));
  });

  test('trang web chính sách khớp với văn bản trong app', () {
    final page = File('store/privacy-policy.html').readAsStringSync();
    final text = File('assets/privacy_vi.txt').readAsStringSync();
    for (final block in text.trim().split(RegExp(r'\r?\n\r?\n'))) {
      expect(page, contains(block.replaceFirst(RegExp('^#+ '), '')));
    }
  });
}
