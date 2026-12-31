import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxtube/core/config/ui_design_config.dart';

void main() {
  group('UiDesignConfig & UiDesignController', () {
    tearDown(() {
      UiDesignController().resetForTest();
    });

    test('parses stored design values and falls back to defaultDesign', () {
      expect(UiDesignConfig.parse('youtube'), UiDesignStyle.youtube);
      expect(UiDesignConfig.parse('original'), UiDesignStyle.original);
      expect(UiDesignConfig.parse(null), UiDesignConfig.defaultDesign);
      expect(UiDesignConfig.parse('unknown'), UiDesignConfig.defaultDesign);
    });

    test('switches cleanly between YouTube Official and FluxTube Original',
        () async {
      final ctrl = UiDesignController();
      ctrl.resetForTest(UiDesignStyle.youtube);
      expect(ctrl.isYouTube, isTrue);
      expect(ctrl.isOriginal, isFalse);

      var notified = 0;
      void listener() => notified++;
      ctrl.addListener(listener);

      await ctrl.setStyle(UiDesignStyle.original, persist: false);
      expect(ctrl.isOriginal, isTrue);
      expect(ctrl.isYouTube, isFalse);
      expect(notified, 1);

      // No duplicate notification when setting the same style
      await ctrl.setStyle(UiDesignStyle.original, persist: false);
      expect(notified, 1);

      await ctrl.setStyle(UiDesignStyle.youtube, persist: false);
      expect(ctrl.isYouTube, isTrue);
      expect(notified, 2);

      ctrl.removeListener(listener);
    });

    testWidgets('UiDesignScope rebuilds dependents when design style changes',
        (tester) async {
      final ctrl = UiDesignController();
      ctrl.resetForTest(UiDesignStyle.youtube);

      await tester.pumpWidget(
        UiDesignScope(
          controller: ctrl,
          child: MaterialApp(
            home: Builder(
              builder: (context) => Text(
                UiDesignScope.isYouTube(context) ? 'YOUTUBE' : 'ORIGINAL',
              ),
            ),
          ),
        ),
      );

      expect(find.text('YOUTUBE'), findsOneWidget);

      await ctrl.setStyle(UiDesignStyle.original, persist: false);
      await tester.pump();
      expect(find.text('ORIGINAL'), findsOneWidget);

      await ctrl.setStyle(UiDesignStyle.youtube, persist: false);
      await tester.pump();
      expect(find.text('YOUTUBE'), findsOneWidget);
    });
  });
}
