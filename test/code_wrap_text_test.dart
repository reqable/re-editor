import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

// Unicode's line breaking allows a break between two `+`, so before this
// change a narrow editor could wrap this line as `... i+` / `+) {`.
const String _loop = '  for (var i = 0; i <= words.length; i++) {';

void main() {
  group('CodeWrapText', () {
    test('adds word joiners only between printable ASCII characters', () {
      final CodeWrapText wrapped = CodeWrapText(_loop);
      expect(wrapped.text.replaceAll('\u2060', ''), _loop);
      for (int offset = 0; offset < _loop.length; offset++) {
        expect(wrapped.text[wrapped.offsetOf(offset)], _loop[offset]);
      }
      expect(CodeWrapText('a b').text, 'a b');
      expect(CodeWrapText('i++').text, 'i\u2060+\u2060+');
      expect(CodeWrapText('"é!"').text, '"é!\u2060"');
    });

    test('a wrapped line breaks only after a space', () {
      final CodeWrapText wrapped = CodeWrapText(_loop);
      // From where `words.length;` fits on a row to where the line does.
      for (double width = 180; width <= 600; width += 10) {
        final TextPainter painter = TextPainter(
          text: TextSpan(
            text: wrapped.text,
            style: const TextStyle(fontSize: 13),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: width);
        for (final row in painter.computeLineMetrics().skip(1)) {
          final int start = painter.getPositionForOffset(
            Offset(0, row.baseline - row.ascent / 2),
          ).offset;
          int offset = 0;
          while (wrapped.offsetOf(offset) < start) {
            offset++;
          }
          expect(_loop[offset - 1], ' ', reason: 'at $width px');
        }
        painter.dispose();
      }
    });
  });

  testWidgets('CodeEditor wraps a line only after a space, and taps land on '
      'the same offsets', (WidgetTester tester) async {
    final CodeLineEditingController controller =
        CodeLineEditingController.fromText(_loop);
    addTearDown(controller.dispose);

    for (double width = 180; width <= 440; width += 20) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: width,
              height: 400,
              child: CodeEditor(
                controller: controller,
                wordWrap: true,
                padding: EdgeInsets.zero,
                style: const CodeEditorStyle(fontSize: 13),
              ),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final Offset origin = tester.getTopLeft(find.byType(CodeEditor));

      // A tap at the left edge of each row puts the caret at its start.
      final Set<int> starts = {};
      for (double y = 2; y < 120; y += 4) {
        await tester.tapAt(origin + Offset(1, y));
        await tester.pump(const Duration(milliseconds: 500));
        starts.add(controller.selection.baseOffset);
      }
      starts.removeAll([0, _loop.length]);
      if (width < 440) {
        expect(starts, isNotEmpty, reason: 'the line wraps at $width px');
      }
      for (final int start in starts) {
        expect(_loop[start - 1], ' ',
            reason: 'a row starts `${_loop.substring(start)}` at $width px');
      }
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
