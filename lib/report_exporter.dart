import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'models.dart';
import 'store.dart';

class _ReportSnapshot {
  const _ReportSnapshot({
    required this.periodLabel,
    required this.fileTag,
    required this.income,
    required this.expense,
    required this.netSaving,
    required this.savingRate,
    required this.byCategory,
    required this.transactions,
    required this.hasArchivedHistory,
  });

  final String periodLabel;
  final String fileTag;
  final int income;
  final int expense;
  final int netSaving;
  final double savingRate;
  final Map<String, int> byCategory;
  final List<TxItem> transactions;
  final bool hasArchivedHistory;

  static _ReportSnapshot fromStore(FinanceStore store, {String? monthKey}) {
    if (monthKey != null) {
      final recap = store.recapForMonth(monthKey);
      return _ReportSnapshot(
        periodLabel: formatMonthLabel(monthKey),
        fileTag: monthKey,
        income: recap.income,
        expense: recap.expense,
        netSaving: recap.netSaving,
        savingRate: recap.savingRate,
        byCategory: recap.expenseByCategory,
        transactions: store.transactionsFor(monthKey: monthKey),
        hasArchivedHistory: recap.hasArchivedHistory,
      );
    }

    var income = 0;
    var expense = 0;
    final byCat = <String, int>{};
    for (final m in store.availableMonths) {
      final r = store.recapForMonth(m);
      income += r.income;
      expense += r.expense;
      r.expenseByCategory.forEach((k, v) {
        byCat[k] = (byCat[k] ?? 0) + v;
      });
    }
    final sorted = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final net = income - expense;
    final rate = income <= 0 ? 0.0 : ((net / income) * 100).clamp(-999.0, 100.0);

    return _ReportSnapshot(
      periodLabel: 'Semua Periode',
      fileTag: 'semua_periode',
      income: income,
      expense: expense,
      netSaving: net,
      savingRate: rate,
      byCategory: Map<String, int>.fromEntries(sorted),
      transactions: store.transactionsFor(),
      hasArchivedHistory: store.archivedMonths.isNotEmpty,
    );
  }
}

Uint8List buildExcelReportBytes(FinanceStore store, {String? monthKey}) {
  final snap = _ReportSnapshot.fromStore(store, monthKey: monthKey);
  final excel = Excel.createExcel();
  final summary = excel['Ringkasan'];
  excel.setDefaultSheet('Ringkasan');
  if (excel.tables.containsKey('Sheet1')) {
    excel.delete('Sheet1');
  }

  summary.appendRow([TextCellValue('Laporan Keuangan LokaSaku')]);
  summary.appendRow([TextCellValue('Periode'), TextCellValue(snap.periodLabel)]);
  summary.appendRow([
    TextCellValue('Tanggal Ekspor'),
    TextCellValue(formatShortDate(store.now)),
  ]);
  summary.appendRow([TextCellValue('')]);

  summary.appendRow([TextCellValue('Ringkasan'), TextCellValue('Nilai')]);
  summary.appendRow([TextCellValue('Total Pemasukan'), IntCellValue(snap.income)]);
  summary.appendRow([TextCellValue('Total Pengeluaran'), IntCellValue(snap.expense)]);
  summary.appendRow([TextCellValue('Selisih Arus Kas'), IntCellValue(snap.netSaving)]);
  summary.appendRow([
    TextCellValue('Rasio Surplus'),
    TextCellValue(snap.income <= 0 ? '-' : '${snap.savingRate.toStringAsFixed(1)}%'),
  ]);
  summary.appendRow([
    TextCellValue('Saldo Siap Pakai (Kantong)'),
    IntCellValue(store.totalSpendableBalance),
  ]);
  summary.appendRow([
    TextCellValue('Total Tabungan (Target)'),
    IntCellValue(store.totalSavedInGoals),
  ]);
  summary.appendRow([
    TextCellValue('Total Uang Keseluruhan'),
    IntCellValue(store.totalWealth),
  ]);
  for (final w in store.wallets) {
    summary.appendRow([
      TextCellValue('Kantong $w'),
      IntCellValue(store.walletBalance(w)),
    ]);
  }
  if (store.settings.limitEnabled) {
    summary.appendRow([
      TextCellValue('Batas Pengeluaran Bulanan'),
      IntCellValue(store.settings.monthlyLimit),
    ]);
  }
  if (store.debts.isNotEmpty) {
    summary.appendRow([
      TextCellValue('Total Sisa Utang'),
      IntCellValue(store.totalPayableRemaining),
    ]);
    summary.appendRow([
      TextCellValue('Total Sisa Piutang'),
      IntCellValue(store.totalReceivableRemaining),
    ]);
  }

  summary.appendRow([TextCellValue('')]);
  summary.appendRow([
    TextCellValue('Pengeluaran per Kategori'),
    TextCellValue('Nominal'),
    TextCellValue('Persen'),
  ]);
  for (final e in snap.byCategory.entries) {
    final pct = snap.expense <= 0
        ? '0%'
        : '${((e.value / snap.expense) * 100).toStringAsFixed(1)}%';
    summary.appendRow([
      TextCellValue(e.key),
      IntCellValue(e.value),
      TextCellValue(pct),
    ]);
  }

  if (store.goals.isNotEmpty) {
    summary.appendRow([TextCellValue('')]);
    summary.appendRow([
      TextCellValue('Target Tabungan'),
      TextCellValue('Terkumpul'),
      TextCellValue('Target'),
      TextCellValue('Progress'),
    ]);
    for (final g in store.goals) {
      summary.appendRow([
        TextCellValue(g.name),
        IntCellValue(g.savedAmount),
        IntCellValue(g.targetAmount),
        TextCellValue('${(g.progress * 100).round()}%'),
      ]);
    }
  }

  final txSheet = excel['Transaksi'];
  txSheet.appendRow([
    TextCellValue('No'),
    TextCellValue('Tanggal'),
    TextCellValue('Tipe'),
    TextCellValue('Sumber Dana'),
    TextCellValue('Kategori'),
    TextCellValue('Nominal'),
    TextCellValue('Catatan'),
  ]);
  for (var i = 0; i < snap.transactions.length; i++) {
    final tx = snap.transactions[i];
    txSheet.appendRow([
      IntCellValue(i + 1),
      TextCellValue(formatShortDate(tx.date)),
      TextCellValue(tx.type.label),
      TextCellValue(tx.wallet),
      TextCellValue(tx.category),
      IntCellValue(tx.amount),
      TextCellValue(tx.note),
    ]);
  }

  if (store.debts.isNotEmpty) {
    final debtSheet = excel['Utang & Piutang'];
    debtSheet.appendRow([
      TextCellValue('No'),
      TextCellValue('Tipe'),
      TextCellValue('Nama'),
      TextCellValue('Total'),
      TextCellValue('Terbayar'),
      TextCellValue('Sisa'),
      TextCellValue('Status'),
      TextCellValue('Jatuh Tempo'),
      TextCellValue('Catatan'),
    ]);
    for (var i = 0; i < store.debts.length; i++) {
      final d = store.debts[i];
      debtSheet.appendRow([
        IntCellValue(i + 1),
        TextCellValue(d.type.label),
        TextCellValue(d.person),
        IntCellValue(d.amount),
        IntCellValue(d.paidAmount),
        IntCellValue(d.remaining),
        TextCellValue(d.isSettled ? 'Lunas' : 'Belum Lunas'),
        TextCellValue(d.dueDate == null ? '-' : formatShortDate(d.dueDate!)),
        TextCellValue(d.note),
      ]);
    }
  }

  final encoded = excel.encode();
  if (encoded == null) {
    throw StateError('Gagal membuat file Excel');
  }
  return Uint8List.fromList(encoded);
}

Future<Uint8List> buildPdfReportBytes(
  FinanceStore store, {
  String? monthKey,
}) async {
  final snap = _ReportSnapshot.fromStore(store, monthKey: monthKey);
  final doc = pw.Document();

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(28),
      footer: (context) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 10),
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: const pw.BoxDecoration(
          border: pw.Border(
            top: pw.BorderSide(color: PdfColors.grey300, width: 0.6),
          ),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'LokaSaku - by uno-void',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
            pw.Text(
              'Hal. ${context.pageNumber} / ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
            ),
          ],
        ),
      ),
      build: (context) => [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Laporan Keuangan LokaSaku',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text(
                  'Periode: ${snap.periodLabel}',
                  style: const pw.TextStyle(
                    fontSize: 11,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
            pw.Text(
              'Dibuat: ${formatShortDate(store.now)}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
            ),
          ],
        ),
        pw.SizedBox(height: 16),
        pw.Row(
          children: [
            _pdfKpiBox('Pemasukan', formatRupiah(snap.income), PdfColors.green700),
            pw.SizedBox(width: 10),
            _pdfKpiBox('Pengeluaran', formatRupiah(snap.expense), PdfColors.red700),
            pw.SizedBox(width: 10),
            _pdfKpiBox(
              'Selisih Periode',
              formatRupiah(snap.netSaving, showPlus: true),
              snap.netSaving >= 0 ? PdfColors.indigo700 : PdfColors.red700,
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Text(
          'Saldo Siap Pakai (Kantong): ${formatRupiah(store.totalSpendableBalance)}  |  '
          'Total Tabungan (Target): ${formatRupiah(store.totalSavedInGoals)}  |  '
          'Total Uang: ${formatRupiah(store.totalWealth)}',
          style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: PdfColors.grey800),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Rasio surplus: ${snap.income <= 0 ? "-" : "${snap.savingRate.toStringAsFixed(1)}%"}'
          '${store.settings.limitEnabled ? "  |  Batas bulanan: ${formatRupiah(store.settings.monthlyLimit)}" : ""}',
          style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Kantong: ${store.wallets.map((w) => '$w ${formatRupiah(store.walletBalance(w))}').join('  |  ')}',
          style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
        ),
        if (snap.byCategory.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          pw.Text(
            'Pengeluaran per Kategori',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 10),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const ['Kategori', 'Nominal', 'Porsi'],
            data: [
              for (final e in snap.byCategory.entries)
                [
                  e.key,
                  formatRupiah(e.value),
                  snap.expense <= 0
                      ? '0%'
                      : '${((e.value / snap.expense) * 100).toStringAsFixed(1)}%',
                ],
            ],
          ),
        ],
        if (store.goals.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          pw.Text(
            'Target Tabungan',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
            cellStyle: const pw.TextStyle(fontSize: 10),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const ['Target', 'Terkumpul', 'Nominal Target', 'Progress'],
            data: [
              for (final g in store.goals)
                [
                  g.name,
                  formatRupiah(g.savedAmount),
                  formatRupiah(g.targetAmount),
                  '${(g.progress * 100).round()}%',
                ],
            ],
          ),
        ],
        if (store.debts.isNotEmpty) ...[
          pw.SizedBox(height: 18),
          pw.Text(
            'Utang & Piutang',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Total Sisa Utang: ${formatRupiah(store.totalPayableRemaining)}  |  '
            'Total Sisa Piutang: ${formatRupiah(store.totalReceivableRemaining)}',
            style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle:
                pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9.5),
            cellStyle: const pw.TextStyle(fontSize: 9.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const [
              'Tipe',
              'Nama',
              'Total',
              'Terbayar',
              'Sisa',
              'Status',
            ],
            data: [
              for (final d in store.debts)
                [
                  d.type.label,
                  d.person,
                  formatRupiah(d.amount),
                  formatRupiah(d.paidAmount),
                  formatRupiah(d.remaining),
                  d.isSettled ? 'Lunas' : 'Belum Lunas',
                ],
            ],
          ),
        ],
        pw.SizedBox(height: 18),
        pw.Text(
          'Daftar Transaksi (${snap.transactions.length})',
          style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        if (snap.transactions.isEmpty)
          pw.Text(
            snap.hasArchivedHistory
                ? 'Detail transaksi periode ini sudah diringkas oleh fitur arsip bulanan.'
                : 'Belum ada transaksi pada periode ini.',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600),
          )
        else
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const ['Tanggal', 'Tipe', 'Dompet', 'Kategori', 'Catatan', 'Nominal'],
            data: [
              for (final tx in snap.transactions)
                [
                  formatShortDate(tx.date),
                  tx.type.label,
                  tx.wallet,
                  tx.category,
                  tx.note.isEmpty ? '-' : tx.note,
                  '${tx.type == TxType.income ? '+' : '-'}${formatRupiah(tx.amount)}',
                ],
            ],
          ),
      ],
    ),
  );

  return doc.save();
}

pw.Widget _pdfKpiBox(String title, String value, PdfColor accent) {
  return pw.Expanded(
    child: pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey300),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: const pw.TextStyle(fontSize: 9.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: accent,
            ),
          ),
        ],
      ),
    ),
  );
}

Future<File> exportAndShareReport(
  FinanceStore store, {
  required bool isPdf,
  String? monthKey,
}) async {
  final snap = _ReportSnapshot.fromStore(store, monthKey: monthKey);
  final bytes = isPdf
      ? await buildPdfReportBytes(store, monthKey: monthKey)
      : buildExcelReportBytes(store, monthKey: monthKey);

  final dir = await getApplicationDocumentsDirectory();
  final exportDir = Directory('${dir.path}${Platform.pathSeparator}exports');
  if (!await exportDir.exists()) {
    await exportDir.create(recursive: true);
  }

  final ext = isPdf ? 'pdf' : 'xlsx';
  final fileName = 'laporan_lokasaku_${snap.fileTag}.$ext';
  final file = File('${exportDir.path}${Platform.pathSeparator}$fileName');
  await file.writeAsBytes(bytes, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path)],
      text: 'Laporan LokaSaku (${snap.periodLabel})',
      subject: fileName,
    ),
  );
  return file;
}
