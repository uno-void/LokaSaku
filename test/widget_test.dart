import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku_tabung/main.dart';
import 'package:saku_tabung/models.dart';
import 'package:saku_tabung/receipt_parser.dart';
import 'package:saku_tabung/report_exporter.dart';
import 'package:saku_tabung/store.dart';
import 'package:saku_tabung/theme_kit.dart';

void main() {
  group('FinanceStore core, custom wallets, edit, search, & auto-archive', () {
    test('default spending limit is 0 and custom wallets rename/archive cleanly',
        () async {
      final dir = await Directory.systemTemp.createTemp('lokasaku_arch_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}data.json');

      var fakeNow = DateTime(2026, 11, 20);
      final store = FinanceStore(storageFile: file, clock: () => fakeNow);
      await store.load();

      expect(store.settings.monthlyLimit, 0);

      await store.renameWallet('Tunai', 'Uang Saku');
      await store.addWallet('Gaji');
      expect(store.wallets, containsAll(['Uang Saku', 'Gaji']));

      await store.addTransaction(
        type: TxType.income,
        amount: 2000000,
        category: 'Gaji',
        wallet: 'Gaji',
        note: 'Gaji Nov',
      );
      await store.addTransaction(
        type: TxType.expense,
        amount: 500000,
        category: 'Makan & Minum',
        wallet: 'Uang Saku',
        note: 'Makan Nov',
      );

      // Next month: monthly income/expense reset to 0, cumulative balance stays 1.500.000
      fakeNow = DateTime(2026, 12, 1);
      expect(store.currentMonthRecap.income, 0);
      expect(store.currentMonthRecap.expense, 0);
      expect(store.totalCumulativeSavings, 1500000);

      final archivedCount = await store.setAutoArchiveMonthly(true);
      expect(archivedCount, 2);
      expect(store.allTransactions, isEmpty);
      expect(store.totalCumulativeSavings, 1500000);
      expect(store.walletBalance('Gaji'), 2000000);
      expect(store.walletBalance('Uang Saku'), -500000);

      await store.renameWallet('Gaji', 'Gaji Utama');
      expect(store.walletBalance('Gaji Utama'), 2000000);

      final reloaded = FinanceStore(storageFile: file, clock: () => fakeNow);
      await reloaded.load();
      expect(reloaded.settings.autoArchiveMonthly, isTrue);
      expect(reloaded.walletBalance('Gaji Utama'), 2000000);
      expect(reloaded.recapForMonth('2026-11').income, 2000000);
    });

    test('edit transaction, search query, wallet filter, recurring, and custom categories',
        () async {
      final store = FinanceStore(
        inMemory: true,
        clock: () => DateTime(2026, 12, 8),
      );

      final tx = await store.addTransaction(
        type: TxType.expense,
        amount: 25000,
        category: 'Makan & Minum',
        wallet: 'E-Wallet',
        note: 'Kopi susu',
      );

      await store.updateTransaction(
        tx.copyWith(amount: 30000, note: 'Kopi susu oat'),
      );
      expect(store.transactionsFor(query: 'oat').single.amount, 30000);
      expect(store.transactionsFor(wallet: 'E-Wallet').length, 1);
      expect(store.transactionsFor(wallet: 'Tunai'), isEmpty);

      await store.addCustomCategory(TxType.expense, 'Skripsi');
      expect(store.categoriesFor(TxType.expense), contains('Skripsi'));
      await store.removeCustomCategory(TxType.expense, 'Skripsi');
      expect(store.categoriesFor(TxType.expense), isNot(contains('Skripsi')));

      await store.addRecurringTemplate(
        name: 'Bayar Kos',
        type: TxType.expense,
        amount: 750000,
        category: 'Tagihan',
        wallet: 'Bank',
      );
      final applied = await store.applyRecurringTemplate(
        store.recurringTemplates.first.id,
      );
      expect(applied, isNotNull);
      expect(applied!.amount, 750000);
      expect(store.walletBalance('Bank'), -750000);
    });

    test(
        'savings goal internal transfer separates Saldo Siap Pakai, Total Tabungan, and Total Uang',
        () async {
      final dir = await Directory.systemTemp.createTemp('lokasaku_goal_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}data.json');

      final store = FinanceStore(
        storageFile: file,
        clock: () => DateTime(2026, 12, 9),
      );
      await store.load();

      await store.addTransaction(
        type: TxType.income,
        amount: 3000000,
        category: 'Gaji',
        wallet: 'Bank',
        note: 'Gaji Des',
      );
      expect(store.walletBalance('Bank'), 3000000);
      expect(store.totalSpendableBalance, 3000000);
      expect(store.totalSavedInGoals, 0);
      expect(store.totalWealth, 3000000);

      // Create goal with initial Rp 500.000 taken from Bank
      await store.addGoal(
        name: 'Beli Laptop',
        targetAmount: 5000000,
        initialSaved: 500000,
        sourceWallet: 'Bank',
      );
      expect(store.walletBalance('Bank'), 2500000);
      expect(store.totalSpendableBalance, 2500000);
      expect(store.totalSavedInGoals, 500000);
      expect(store.totalWealth, 3000000);
      // Transfer into savings must NOT inflate monthly expense
      expect(store.currentMonthRecap.expense, 0);

      // Deposit another Rp 300.000 from Bank
      final goalId = store.goals.single.id;
      await store.adjustGoalAmount(goalId, 300000, wallet: 'Bank');
      expect(store.walletBalance('Bank'), 2200000);
      expect(store.totalSavedInGoals, 800000);
      expect(store.totalWealth, 3000000);

      // Withdraw Rp 200.000 back to Tunai
      await store.adjustGoalAmount(goalId, -200000, wallet: 'Tunai');
      expect(store.walletBalance('Tunai'), 200000);
      expect(store.walletBalance('Bank'), 2200000);
      expect(store.totalSpendableBalance, 2400000);
      expect(store.totalSavedInGoals, 600000);
      expect(store.totalWealth, 3000000);

      // Rename Bank -> Rekening BCA preserves transfer ledger
      await store.renameWallet('Bank', 'Rekening BCA');
      expect(store.walletBalance('Rekening BCA'), 2200000);

      // Persist & reload from JSON
      final reloaded = FinanceStore(
        storageFile: file,
        clock: () => DateTime(2026, 12, 9),
      );
      await reloaded.load();
      expect(reloaded.walletBalance('Rekening BCA'), 2200000);
      expect(reloaded.walletBalance('Tunai'), 200000);
      expect(reloaded.totalSpendableBalance, 2400000);
      expect(reloaded.totalSavedInGoals, 600000);
      expect(reloaded.totalWealth, 3000000);

      // Deleting goal returns remaining Rp 600.000 to first wallet (Tunai)
      await reloaded.deleteGoal(goalId);
      expect(reloaded.totalSavedInGoals, 0);
      expect(reloaded.totalSpendableBalance, 3000000);
      expect(reloaded.totalWealth, 3000000);

      // Removing a wallet with balance migrates its ledger cleanly into fallback wallet
      await reloaded.removeWallet('Rekening BCA');
      expect(reloaded.wallets, isNot(contains('Rekening BCA')));
      expect(reloaded.walletBalance('Tunai'), 3000000);
      expect(reloaded.totalSpendableBalance, 3000000);

      // Case-only wallet rename (e.g. "Tunai" -> "tunai" -> "TUNAI") works cleanly
      await reloaded.renameWallet('Tunai', 'tunai');
      expect(reloaded.wallets, contains('tunai'));
      expect(reloaded.walletBalance('tunai'), 3000000);
      await reloaded.renameWallet('tunai', 'TUNAI');
      expect(reloaded.wallets, contains('TUNAI'));
      expect(reloaded.walletBalance('TUNAI'), 3000000);

      // Deleting a legacy goal (no sourceWallet transfer) never creates stuck phantom money
      await reloaded.resetAllData();
      expect(reloaded.totalSpendableBalance, 0);
      await reloaded.addGoal(
        name: 'Legacy Goal',
        targetAmount: 1000000,
        initialSaved: 400000,
      );
      await reloaded.deleteGoal(reloaded.goals.single.id);
      expect(reloaded.totalSpendableBalance, 0);
      expect(reloaded.walletBalance('TUNAI'), 0);
    });

    test('auto-scheduled recurring template executes on due day once per month & debts sync cleanly',
        () async {
      final dir = await Directory.systemTemp.createTemp('lokasaku_debt_');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}${Platform.pathSeparator}data.json');

      var fakeNow = DateTime(2026, 12, 10);
      final store = FinanceStore(storageFile: file, clock: () => fakeNow);
      await store.load();

      await store.addTransaction(
        type: TxType.income,
        amount: 2000000,
        category: 'Gaji',
        wallet: 'Bank',
      );

      // Schedule auto expense on day 15 -> does not fire on day 10
      final executedNow = await store.addRecurringTemplate(
        name: 'WiFi Kos',
        type: TxType.expense,
        amount: 150000,
        category: 'Tagihan',
        wallet: 'Bank',
        autoDay: 15,
      );
      expect(executedNow, isFalse);
      expect(store.walletBalance('Bank'), 2000000);

      // Advance to Dec 15 -> fires automatically once
      fakeNow = DateTime(2026, 12, 15);
      final ran1 = await store.runDueRecurringTemplates();
      expect(ran1, ['WiFi Kos']);
      expect(store.walletBalance('Bank'), 1850000);

      // Running again in same month does NOT duplicate
      final ran2 = await store.runDueRecurringTemplates();
      expect(ran2, isEmpty);
      expect(store.walletBalance('Bank'), 1850000);

      // Advance to Jan 15 -> fires again for January
      fakeNow = DateTime(2027, 1, 15);
      final ran3 = await store.runDueRecurringTemplates();
      expect(ran3, ['WiFi Kos']);
      expect(store.walletBalance('Bank'), 1700000);
      expect(store.autoRecurringNotices, isNotEmpty);
      store.dismissAutoRecurringNotices();
      expect(store.autoRecurringNotices, isEmpty);

      // Day 30 template automatically clamps to Feb 28 in non-leap February 2027
      await store.addRecurringTemplate(
        name: 'Kos Akhir Bulan',
        type: TxType.expense,
        amount: 500000,
        category: 'Tagihan',
        wallet: 'Bank',
        autoDay: 30,
      );
      fakeNow = DateTime(2027, 2, 28);
      final ranFeb = await store.runDueRecurringTemplates();
      expect(ranFeb, containsAll(['WiFi Kos', 'Kos Akhir Bulan']));
      expect(store.walletBalance('Bank'), 1050000);
      // Restore Bank balance to 1.700.000 for debt assertions below
      await store.addTransaction(
        type: TxType.income,
        amount: 650000,
        category: 'Bonus',
        wallet: 'Bank',
      );

      // Utang & Piutang with wallet sync
      final piutang = await store.addDebt(
        type: DebtType.receivable,
        person: 'Budi',
        amount: 200000,
        wallet: 'Bank',
        note: 'Talangin makan',
        syncWallet: true,
      );
      expect(store.walletBalance('Bank'), 1500000);
      expect(store.totalReceivableRemaining, 200000);

      // Partial repayment Rp 120.000
      await store.payDebt(piutang.id, 120000, wallet: 'Bank', syncWallet: true);
      expect(store.walletBalance('Bank'), 1620000);
      expect(store.totalReceivableRemaining, 80000);
      expect(store.debts.single.isSettled, isFalse);

      // Final repayment Rp 80.000 settles debt
      await store.payDebt(piutang.id, 80000, wallet: 'Bank', syncWallet: true);
      expect(store.walletBalance('Bank'), 1700000);
      expect(store.totalReceivableRemaining, 0);
      expect(store.debts.single.isSettled, isTrue);

      // Persists across JSON reload
      final reloaded = FinanceStore(storageFile: file, clock: () => fakeNow);
      await reloaded.load();
      expect(reloaded.debts.length, 1);
      expect(reloaded.debts.single.isSettled, isTrue);
      expect(reloaded.recurringTemplates.first.autoDay, 15);
      expect(reloaded.recurringTemplates.last.autoDay, 30);
    });
  });

  group('Offline receipt parser (spatial boundingBox), Rupiah helpers, & exporters', () {
    test('merges split left/right receipt columns via Y-coordinate boundingBox', () {
      // Simulates ML Kit putting labels in one block and amounts in another block
      const boxes = [
        OcrLineBox(text: 'ALFAMART KAMPUS', left: 20, top: 10, bottom: 32),
        OcrLineBox(text: 'TOTAL', left: 20, top: 140, bottom: 162),
        OcrLineBox(text: 'TUNAI', left: 20, top: 175, bottom: 197),
        OcrLineBox(text: 'KEMBALI', left: 20, top: 210, bottom: 232),
        OcrLineBox(text: 'Rp 27.500', left: 280, top: 142, bottom: 164),
        OcrLineBox(text: 'Rp 50.000', left: 280, top: 176, bottom: 198),
        OcrLineBox(text: 'Rp 22.500', left: 280, top: 211, bottom: 233),
      ];
      final result = parseRecognizedLines(boxes);
      expect(result.amount, 27500);
      expect(result.merchant, 'ALFAMART KAMPUS');
      expect(result.suggestedCategory, 'Belanja');
    });

    test('handles OCR letter O noise & Rupiah helpers', () {
      const sample = '''
KOPI KENANGAN MANTAN
GRAND TOTAL
Rp 45.00O,00
''';
      final result = parseReceiptText(sample);
      expect(result.amount, 45000);
      expect(result.suggestedCategory, 'Makan & Minum');

      final formatter = RupiahInputFormatter();
      final formatted = formatter.formatEditUpdate(
        const TextEditingValue(),
        const TextEditingValue(text: '250000'),
      );
      expect(formatted.text, '250.000');
      // Backspacing over the '.' separator deletes the digit before it cleanly
      final afterDotBackspace = formatter.formatEditUpdate(
        const TextEditingValue(
          text: '250.000',
          selection: TextSelection.collapsed(offset: 4),
        ),
        const TextEditingValue(
          text: '250000',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(afterDotBackspace.text, '25.000');
      expect(formatRupiahReadable(250000), '250 ribu');
      expect(formatDisplayMoney(250000, hidden: true), 'Rp ••••••');
    });

    test('builds valid XLSX and PDF bytes offline', () async {
      final store = FinanceStore(
        inMemory: true,
        clock: () => DateTime(2026, 12, 8),
      );
      await store.addTransaction(
        type: TxType.income,
        amount: 1500000,
        category: 'Uang Saku',
        wallet: 'Bank',
      );
      await store.addTransaction(
        type: TxType.expense,
        amount: 35000,
        category: 'Makan & Minum',
        wallet: 'Tunai',
        note: 'Nasi Padang',
      );
      await store.addDebt(
        type: DebtType.receivable,
        person: 'Raka',
        amount: 100000,
        wallet: 'Tunai',
        note: 'Talangin bensin',
        syncWallet: false,
      );

      final xlsx = buildExcelReportBytes(store, monthKey: '2026-12');
      expect(utf8.decode(xlsx.sublist(0, 2)), 'PK');

      final pdf = await buildPdfReportBytes(store, monthKey: '2026-12');
      expect(utf8.decode(pdf.sublist(0, 4)), '%PDF');
    });
  });

  testWidgets(
      'LokaSaku v2.0 UI: all 4 fintech themes & all tabs render cleanly at Normal & Large font on compact phone',
      (tester) async {
    tester.view.physicalSize = const Size(380, 840);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    expect(AppThemeMode.values.length, 4);
    expect(AppThemeMode.fromName('retro'), AppThemeMode.voltLime);
    expect(AppThemeMode.fromName('clay'), AppThemeMode.cute);
    expect(AppThemeMode.fromName('minimalism'), AppThemeMode.lightClean);
    expect(AppThemeMode.fromName('sageMint'), AppThemeMode.sageMint);

    var fakeNow = DateTime(2026, 11, 25);
    final store = FinanceStore(inMemory: true, clock: () => fakeNow);
    await store.addTransaction(
      type: TxType.income,
      amount: 1800000,
      category: 'Gaji',
      wallet: 'Bank',
      note: 'Gaji Nov',
    );
    await store.addGoal(
      name: 'Dana Darurat',
      targetAmount: 2000000,
      initialSaved: 300000,
      sourceWallet: 'Bank',
    );
    // Advance into December -> Saldo Siap Pakai must still show Rp 1.500.000
    fakeNow = DateTime(2026, 12, 2);

    await tester.pumpWidget(SakuTabungApp(store: store));
    // Verify splash screen shows LokaSaku + uno-void credit first
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('LokaSaku'), findsOneWidget);
    expect(find.text('by uno-void'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(milliseconds: 100));

    // Beranda shows clean fintech hero + 4 circular quick actions + Kantong
    expect(find.text('Saldo Siap Pakai'), findsOneWidget);
    expect(find.text('Rp 1.500.000'), findsWidgets);
    expect(find.text('Keluar'), findsWidgets);
    expect(find.text('Masuk'), findsWidgets);
    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('Rutin'), findsOneWidget);

    // With 3 default wallets: top 2 are half-width, 3rd (odd) spans full width
    final tunaiCard = tester.getSize(
      find.ancestor(of: find.text('Tunai'), matching: find.byType(ThemedCard)).first,
    );
    final ewalletCard = tester.getSize(
      find.ancestor(of: find.text('E-Wallet'), matching: find.byType(ThemedCard)).first,
    );
    expect(ewalletCard.width, greaterThan(tunaiCard.width * 1.6));

    // Switch through all 4 curated themes in Pengaturan
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();

    for (final entry in const [
      ('Light Clean', AppThemeMode.lightClean),
      ('Volt Lime', AppThemeMode.voltLime),
      ('Cute', AppThemeMode.cute),
      ('Sage Mint', AppThemeMode.sageMint),
    ]) {
      final finder = find.text(entry.$1);
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
      expect(store.settings.themeMode, entry.$2);
    }

    // Verify Pengaturan & all 4 themes on Beranda render cleanly at Large font on 380px width
    await store.setFontScale(FontScaleOption.large);
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    // Sage Mint has no non-functional NFC strip
    expect(find.byIcon(Icons.sensors_rounded), findsNothing);

    for (final mode in AppThemeMode.values) {
      await store.setThemeMode(mode);
      await tester.pumpAndSettle();
      expect(find.text('Saldo Siap Pakai'), findsOneWidget);
    }

    // Volt Lime: full-width Total Uang block & collapsible chevron toggle
    await store.setThemeMode(AppThemeMode.voltLime);
    await tester.pumpAndSettle();
    expect(find.text('Total Uang'), findsOneWidget);
    await tester.tap(find.byTooltip('Sembunyikan ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('Total Uang'), findsNothing);
    await tester.tap(find.byTooltip('Tampilkan ringkasan'));
    await tester.pumpAndSettle();
    expect(find.text('Total Uang'), findsOneWidget);

    // Verify floating capsule nav & all 3 sub-tabs in Rencana (Target, Utang, Anggaran)
    await tester.tap(find.text('Rencana'));
    await tester.pumpAndSettle();
    expect(find.text('Dana Darurat'), findsOneWidget);

    await tester.tap(find.text('Utang (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Total Utang'), findsOneWidget);
    expect(find.text('Total Piutang'), findsOneWidget);

    await tester.tap(find.text('Anggaran'));
    await tester.pumpAndSettle();
    expect(find.text('Batas Pengeluaran Bulanan'), findsOneWidget);

    // Verify Rekap & Riwayat tabs
    await tester.tap(find.text('Rekap'));
    await tester.pumpAndSettle();
    expect(find.text('Rekap Bulanan'), findsOneWidget);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Grafik Arus Kas'), findsOneWidget);

    // Verify center (+) button opens Catat Transaksi sheet
    await tester.tap(find.byTooltip('Catat Transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Catat Transaksi'), findsOneWidget);
  });
}
