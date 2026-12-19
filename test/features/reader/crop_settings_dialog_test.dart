import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/reader/crop_settings_dialog.dart';
import 'package:venera_next/features/reader/image_position.dart';
import 'package:venera_next/features/reader/reader_image_masks.dart';
import 'package:venera_next/features/reader/reader_image_tools.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/image_crop.dart';
import 'package:venera_next/foundation/reader_border_crop.dart';

void main() {
  testWidgets(
    'crop controls fit a narrow screen with large text and return a reversible setting',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      ReaderCrop? selected;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  selected = await showDialog<ReaderCrop>(
                    context: context,
                    builder: (_) => const ReaderCropDialog(
                      initial: ReaderCrop(mode: 'manual', left: .1),
                    ),
                  );
                },
                child: const Text('打开裁剪'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('打开裁剪'));
      await tester.pumpAndSettle();
      expect(find.byType(Slider), findsNWidgets(4));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('应用'));
      await tester.pumpAndSettle();
      expect(selected?.mode, 'manual');
      expect(selected?.left, .1);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'unified per-book crop merges legacy settings without double-cropping and respects masks',
    () async {
      final temp = Directory.systemTemp.createTempSync('crop-test-');
      App.dataPath = temp.path;
      App.cachePath = temp.path;
      final prevCrop = appdata.settings['readerImageCrop'];
      final prevComic = appdata.settings['comicSpecificSettings'];
      final prevMasks = appdata.settings['readerImageMasks'];
      addTearDown(() {
        appdata.settings['readerImageCrop'] = prevCrop;
        appdata.settings['comicSpecificSettings'] = prevComic;
        appdata.settings['readerImageMasks'] = prevMasks;
        if (temp.existsSync()) temp.deleteSync(recursive: true);
      });
      appdata.settings['readerImageCrop'] = <String, dynamic>{};
      appdata.settings['comicSpecificSettings'] = <String, dynamic>{};
      appdata.settings['readerImageMasks'] = <String, dynamic>{};
      // Upstream manual border crop is picked up when readerImageCrop is absent.
      appdata.settings.setComicReaderBorderCrop(
        'book-a',
        'src',
        ReaderBorderCrop.manual(
          0.12,
          0.04,
          swapSidesOn: ReaderBorderCropAlternation.even,
        ),
      );
      final fromLegacy = ReaderImageTools.crop('book-a', 'src');
      expect(fromLegacy.mode, 'manual');
      expect(fromLegacy.left, 0.12);
      expect(fromLegacy.right, 0.04);
      expect(fromLegacy.swapSidesOn, 'even');

      const address = ReaderImageAddress(
        imageKey: 'p1.png',
        sourceKey: 'src',
        comicId: 'book-a',
        chapterId: 'ch1',
      );
      // Left/right-only manual crop uses render crop exclusively (no pixel crop).
      expect(
        ReaderImageTools.pixelCropForImage(
          address,
          fromLegacy,
          imageNumber: 1,
        ).enabled,
        isFalse,
      );
      expect(
        ReaderImageTools.renderInsetsForImage(
          address,
          fromLegacy,
          imageNumber: 1,
        ),
        (left: 0.12, right: 0.04),
      );
      expect(
        ReaderImageTools.renderInsetsForImage(
          address,
          fromLegacy,
          imageNumber: 2,
        ),
        (left: 0.04, right: 0.12),
      );
      // Mask disables render/pixel crop without deleting stored crop setting.
      await ReaderImageMasks.write(address, const [
        Rect.fromLTRB(0.1, 0.1, 0.5, 0.5),
      ], const Color(0xFFFFFFFF));
      expect(
        ReaderImageTools.renderInsetsForImage(
          address,
          fromLegacy,
          imageNumber: 1,
        ),
        isNull,
      );
      expect(ReaderImageTools.crop('book-a', 'src').enabled, isTrue);
      // 4-side manual crop uses pixel crop exclusively (no render crop).
      const fourSide = ReaderCrop(
        mode: 'manual',
        left: 0.1,
        top: 0.05,
        right: 0.02,
        bottom: 0.05,
        swapSidesOn: 'odd',
      );
      await ReaderImageMasks.write(address, const [], const Color(0xFFFFFFFF));
      expect(
        ReaderImageTools.renderInsetsForImage(
          address,
          fourSide,
          imageNumber: 1,
        ),
        isNull,
      );
      final oddPixel = ReaderImageTools.pixelCropForImage(
        address,
        fourSide,
        imageNumber: 1,
      );
      expect(oddPixel.usesPixelCrop, isTrue);
      expect((oddPixel.left, oddPixel.right), (0.02, 0.1));
      // Turning off preserves legacy manual insets in ReaderBorderCrop.
      await ReaderImageTools.saveCrop('book-a', 'src', const ReaderCrop());
      expect(ReaderImageTools.crop('book-a', 'src').enabled, isFalse);
      final recovered = appdata.settings
          .readerSettings('book-a', 'src')
          .borderCrop;
      expect(recovered.mode, ReaderBorderCropMode.off);
      expect((recovered.left, recovered.right), (0.12, 0.04));
    },
  );
}
