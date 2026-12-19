import 'reader_image_masks.dart';
import 'image_position.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/image_crop.dart';
import 'package:venera_next/foundation/reader_border_crop.dart';

abstract final class ReaderImageTools {
  static String _key(String comicId, String? sourceKey) => sha256
      .convert(utf8.encode(jsonEncode([sourceKey ?? 'local', comicId])))
      .toString();

  static ReaderCrop cropForImage(
    ReaderImageAddress address,
    ReaderCrop crop, {
    int? imageNumber,
  }) {
    if (ReaderImageMasks.read(address).isNotEmpty) return const ReaderCrop();
    return imageNumber == null ? crop : crop.forPage(imageNumber);
  }

  static ReaderCrop pixelCropForImage(
    ReaderImageAddress address,
    ReaderCrop crop, {
    int? imageNumber,
  }) {
    final effective = cropForImage(address, crop, imageNumber: imageNumber);
    return effective.usesPixelCrop ? effective : const ReaderCrop();
  }

  static ReaderBorderInsets? renderInsetsForImage(
    ReaderImageAddress address,
    ReaderCrop crop, {
    required int imageNumber,
  }) {
    final effective = cropForImage(address, crop, imageNumber: imageNumber);
    return effective.usesRenderCrop
        ? (left: effective.left, right: effective.right)
        : null;
  }

  static ReaderCrop _fromBorderCrop(ReaderBorderCrop border) =>
      border.mode == ReaderBorderCropMode.manual
      ? ReaderCrop(
          mode: 'manual',
          left: border.left.clamp(0, .4).toDouble(),
          right: border.right.clamp(0, .4).toDouble(),
          swapSidesOn: border.swapSidesOn.name,
        )
      : const ReaderCrop();

  static ReaderBorderCrop _toBorderCrop(
    ReaderCrop crop,
    ReaderBorderCrop previous,
  ) {
    final swap = switch (crop.swapSidesOn) {
      'even' => ReaderBorderCropAlternation.even,
      'odd' => ReaderBorderCropAlternation.odd,
      _ => ReaderBorderCropAlternation.none,
    };
    if (crop.mode == 'manual' && crop.top == 0 && crop.bottom == 0) {
      return ReaderBorderCrop.manual(crop.left, crop.right, swapSidesOn: swap);
    }
    // Keep any previous manual side insets recoverable when switching off/auto.
    return previous.withMode(ReaderBorderCropMode.off);
  }

  static ReaderCrop crop(String comicId, String? sourceKey) {
    final values = appdata.settings['readerImageCrop'];
    final key = _key(comicId, sourceKey);
    if (values is Map && values.containsKey(key)) {
      return ReaderCrop.fromJson(values[key]);
    }
    // Fall back to upstream per-book manual crop; retired global auto stays off.
    if (sourceKey != null) {
      final border = appdata.settings
          .readerSettings(comicId, sourceKey)
          .borderCrop;
      if (border.mode == ReaderBorderCropMode.manual) {
        return _fromBorderCrop(border);
      }
    }
    return const ReaderCrop();
  }

  static void syncFromBorderCrop(
    Settings draft,
    String comicId,
    String sourceKey,
    ReaderBorderCrop border,
  ) {
    final raw = draft['readerImageCrop'];
    final values = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final key = _key(comicId, sourceKey);
    if (border.mode == ReaderBorderCropMode.manual) {
      values[key] = _fromBorderCrop(border).toJson();
    } else {
      values.remove(key);
    }
    draft['readerImageCrop'] = values;
  }

  static Future<void> saveCrop(
    String comicId,
    String? sourceKey,
    ReaderCrop crop,
  ) => appdata.updateSettings((settings) {
    final raw = settings['readerImageCrop'];
    final values = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    final key = _key(comicId, sourceKey);
    if (crop.enabled) {
      values[key] = crop.toJson();
    } else {
      values.remove(key);
    }
    settings['readerImageCrop'] = values;
    if (sourceKey != null) {
      final current = settings.readerSettings(comicId, sourceKey).borderCrop;
      if (current.mode == ReaderBorderCropMode.manual ||
          (crop.mode == 'manual' && crop.top == 0 && crop.bottom == 0)) {
        settings.setComicReaderBorderCrop(
          comicId,
          sourceKey,
          _toBorderCrop(crop, current),
        );
      }
    }
  });
}
