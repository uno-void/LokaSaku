import 'dart:math' as math;

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

class ReceiptParseResult {
  const ReceiptParseResult({
    required this.amount,
    required this.merchant,
    required this.suggestedCategory,
    required this.rawText,
  });

  final int? amount;
  final String merchant;
  final String suggestedCategory;
  final String rawText;
}

/// Lightweight bounding-box text line used for spatial row reconstruction.
class OcrLineBox {
  const OcrLineBox({
    required this.text,
    required this.left,
    required this.top,
    required this.bottom,
  });

  final String text;
  final double left;
  final double top;
  final double bottom;

  double get centerY => (top + bottom) / 2;
  double get height => math.max(1.0, bottom - top);
}

final _totalStrongRegex = RegExp(
  r'\b(GRAND\s*TOTAL|TOTAL\s*BAYAR|TOTAL\s*BELANJA|TOTAL\s*HARGA|NET\s*TOTAL|NETTO|TOTAL\s*TAGIHAN|HARGA\s*JUAL|TOTAL)\b',
  caseSensitive: false,
);

final _totalFallbackRegex = RegExp(
  r'\b(SUB\s*TOTAL|SUBTOTAL|JUMLAH|AMOUNT|TAGIHAN|BAYAR)\b',
  caseSensitive: false,
);

final _ignoreLineRegex = RegExp(
  r'\b(KEMBALI|CHANGE|TUNAI|CASH|DEBIT|QRIS|TRANSFER|DISKON|DISC|HEMAT|POIN|POINT|PPN|PAJAK|TAX|QTY|ITEM|NO\.|TELP|NPWP|TGL|DATE|JAM|TIME)\b',
  caseSensitive: false,
);

final _amountTokenRegex = RegExp(
  r'(?:RP\.?\s*|IDR\s*)?(\d{1,3}(?:[.,\s]\d{3})+(?:[.,]\d{2})?|\d{4,9})',
  caseSensitive: false,
);

/// Groups spatially aligned OCR lines by Y-coordinate so left-column labels
/// ("TOTAL") and right-column amounts ("Rp 25.000") merge onto the same line.
ReceiptParseResult parseRecognizedLines(List<OcrLineBox> boxes) {
  if (boxes.isEmpty) {
    return const ReceiptParseResult(
      amount: null,
      merchant: 'Struk Belanja',
      suggestedCategory: 'Belanja',
      rawText: '',
    );
  }

  final sorted = List<OcrLineBox>.from(boxes)
    ..sort((a, b) => a.centerY.compareTo(b.centerY));

  final rows = <List<OcrLineBox>>[];
  for (final box in sorted) {
    if (box.text.trim().isEmpty) continue;
    List<OcrLineBox>? targetRow;
    for (final row in rows) {
      final ref = row.first;
      final tolerance = math.max(ref.height, box.height) * 0.65;
      if ((box.centerY - ref.centerY).abs() <= tolerance) {
        targetRow = row;
        break;
      }
    }
    if (targetRow != null) {
      targetRow.add(box);
    } else {
      rows.add([box]);
    }
  }

  final mergedLines = <String>[];
  for (final row in rows) {
    row.sort((a, b) => a.left.compareTo(b.left));
    mergedLines.add(row.map((e) => e.text.trim()).join(' '));
  }
  return parseReceiptText(mergedLines.join('\n'));
}

/// Pure offline receipt parser for Indonesian thermal receipts.
ReceiptParseResult parseReceiptText(String rawText) {
  final lines = rawText
      .split(RegExp(r'\r?\n'))
      .map((l) => l.trim())
      .where((l) => l.isNotEmpty)
      .toList();

  int? strongTotal;
  int? fallbackTotal;
  var largestPlausible = 0;

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final amounts = _extractAmounts(line);

    if (_totalStrongRegex.hasMatch(line) &&
        !RegExp(r'\bSUB\s*TOTAL|SUBTOTAL\b', caseSensitive: false)
            .hasMatch(line)) {
      if (amounts.isNotEmpty) {
        strongTotal = amounts.last;
      } else if (i + 1 < lines.length) {
        final nextAmounts = _extractAmounts(lines[i + 1]);
        if (nextAmounts.isNotEmpty) strongTotal = nextAmounts.last;
      }
      continue;
    }

    if (_totalFallbackRegex.hasMatch(line) &&
        !RegExp(r'\bKEMBALI|CHANGE|TUNAI|CASH\b', caseSensitive: false)
            .hasMatch(line)) {
      if (amounts.isNotEmpty) {
        fallbackTotal = amounts.last;
      } else if (i + 1 < lines.length) {
        final nextAmounts = _extractAmounts(lines[i + 1]);
        if (nextAmounts.isNotEmpty) fallbackTotal = nextAmounts.last;
      }
      continue;
    }

    if (!_ignoreLineRegex.hasMatch(line)) {
      for (final value in amounts) {
        if (value > largestPlausible) largestPlausible = value;
      }
    }
  }

  final pickedAmount = strongTotal ??
      fallbackTotal ??
      (largestPlausible >= 500 ? largestPlausible : null);

  return ReceiptParseResult(
    amount: pickedAmount,
    merchant: _extractMerchant(lines),
    suggestedCategory: _guessCategory(rawText),
    rawText: rawText,
  );
}

List<int> _extractAmounts(String line) {
  final normalized = line
      .replaceAllMapped(RegExp(r'(?<=\d)[Oo](?=[\d.,\s]|$)'), (_) => '0')
      .replaceAll(RegExp(r'\b\d{1,2}[/-]\d{1,2}[/-]\d{2,4}\b'), ' ')
      .replaceAll(RegExp(r'\b\d{1,2}:\d{2}(?::\d{2})?\b'), ' ');

  final results = <int>[];
  for (final match in _amountTokenRegex.allMatches(normalized)) {
    var token = (match.group(1) ?? '').trim();
    if (token.isEmpty) continue;

    // Strip decimal cents like ",00" or ".00" when preceded by thousand separator.
    if (RegExp(r'[.,\s]\d{3}[.,]\d{2}$').hasMatch(token)) {
      token = token.substring(0, token.length - 3);
    }

    final digits = token.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 9) continue; // Ignore barcode / phone numbers.
    final value = int.tryParse(digits);
    if (value != null && value >= 500 && value <= 500000000) {
      results.add(value);
    }
  }
  return results;
}

String _extractMerchant(List<String> lines) {
  for (final line in lines.take(5)) {
    final cleaned = line.replaceAll(RegExp(r'[^A-Za-z0-9 &.-]'), '').trim();
    if (cleaned.length < 3) continue;
    final upper = cleaned.toUpperCase();
    if (upper.startsWith('JL.') ||
        upper.startsWith('JALAN ') ||
        upper.startsWith('NPWP') ||
        upper.startsWith('TELP') ||
        upper.startsWith('STRUK') ||
        upper.startsWith('TERIMA KASIH')) {
      continue;
    }
    final letters = RegExp(r'[A-Za-z]').allMatches(cleaned).length;
    if (letters < 3) continue;
    return cleaned.length > 36 ? cleaned.substring(0, 36) : cleaned;
  }
  return 'Struk Belanja';
}

String _guessCategory(String text) {
  final upper = text.toUpperCase();
  if (RegExp(
          r'KOPI|COFFEE|CAFE|WARUNG|RESTO|MIE|BAKSO|NASI|AYAM|TEH|MCD|KFC|STARBUCKS|HOKBEN|CHATIME|MIXUE')
      .hasMatch(upper)) {
    return 'Makan & Minum';
  }
  if (RegExp(
          r'INDOMARET|ALFAMART|ALFAMIDI|SUPERINDO|HYPERMART|MINIMARKET|MART|TOKO|SWALAYAN')
      .hasMatch(upper)) {
    return 'Belanja';
  }
  if (RegExp(r'PERTAMINA|SPBU|PERTALITE|PERTAMAX|PARKIR|GRAB|GOJEK|TRANS|KERETA|TOL')
      .hasMatch(upper)) {
    return 'Transport';
  }
  if (RegExp(r'PLN|LISTRIK|PDAM|PULSA|PAKET DATA|WIFI|INDIHOME|BPJS')
      .hasMatch(upper)) {
    return 'Tagihan';
  }
  if (RegExp(r'APOTEK|KIMIA FARMA|KLINIK|RUMAH SAKIT|OBAT').hasMatch(upper)) {
    return 'Kesehatan';
  }
  return 'Belanja';
}

/// Captures or picks a receipt photo and runs on-device ML Kit OCR (100% offline).
Future<ReceiptParseResult?> scanReceiptOffline(ImageSource source) async {
  final picker = ImagePicker();
  final picked = await picker.pickImage(
    source: source,
    imageQuality: 85,
    maxWidth: 1600,
  );
  if (picked == null) return null;

  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final input = InputImage.fromFilePath(picked.path);
    final recognized = await recognizer.processImage(input);

    final boxes = <OcrLineBox>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        final rect = line.boundingBox;
        boxes.add(
          OcrLineBox(
            text: line.text,
            left: rect.left,
            top: rect.top,
            bottom: rect.bottom,
          ),
        );
      }
    }
    if (boxes.isNotEmpty) {
      return parseRecognizedLines(boxes);
    }
    return parseReceiptText(recognized.text);
  } finally {
    await recognizer.close();
  }
}
