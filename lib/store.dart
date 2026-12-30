import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'models.dart';

// shortcut: stores all state in one atomic JSON file; move to SQLite if
// unarchived transactions exceed ~10,000 rows and load time becomes noticeable.
class FinanceStore extends ChangeNotifier {
  FinanceStore({
    this._storageFile,
    DateTime Function()? clock,
    bool inMemory = false,
  })  : _clock = clock ?? DateTime.now,
        _inMemory = inMemory,
        _loaded = inMemory;

  File? _storageFile;
  final DateTime Function() _clock;
  final bool _inMemory;

  final List<TxItem> _transactions = [];
  final List<SavingGoal> _goals = [];
  final List<RecurringTemplate> _recurringTemplates = [];
  final List<DebtItem> _debts = [];
  final List<String> _autoRecurringNotices = [];
  final Map<String, ArchivedMonth> _archivedMonths = {};
  final Map<String, int> _goalWalletTransfers = {};
  AppSettings _settings = const AppSettings();
  bool _loaded;
  int _idCounter = 0;
  Future<void> _saveQueue = Future<void>.value();

  bool get isLoaded => _loaded;
  AppSettings get settings => _settings;
  List<TxItem> get allTransactions => List.unmodifiable(_transactions);
  List<SavingGoal> get goals => List.unmodifiable(_goals);
  List<RecurringTemplate> get recurringTemplates =>
      List.unmodifiable(_recurringTemplates);
  List<String> get autoRecurringNotices =>
      List.unmodifiable(_autoRecurringNotices);
  void dismissAutoRecurringNotices() {
    if (_autoRecurringNotices.isEmpty) return;
    _autoRecurringNotices.clear();
    notifyListeners();
  }
  List<DebtItem> get debts => List.unmodifiable(_debts);
  List<DebtItem> get activeDebts =>
      List.unmodifiable(_debts.where((d) => !d.isSettled));
  int get totalPayableRemaining => _debts
      .where((d) => d.type == DebtType.payable && !d.isSettled)
      .fold<int>(0, (sum, d) => sum + d.remaining);
  int get totalReceivableRemaining => _debts
      .where((d) => d.type == DebtType.receivable && !d.isSettled)
      .fold<int>(0, (sum, d) => sum + d.remaining);
  Map<String, ArchivedMonth> get archivedMonths =>
      Map.unmodifiable(_archivedMonths);

  List<String> get wallets => List.unmodifiable(_settings.wallets);

  DateTime get now => _clock();
  String get currentMonthKey => monthKeyOf(now);

  MonthlyRecap get currentMonthRecap => recapForMonth(currentMonthKey);

  List<String> categoriesFor(TxType type) {
    final base = type == TxType.income ? incomeCategories : expenseCategories;
    final custom = type == TxType.income
        ? _settings.customIncomeCategories
        : _settings.customExpenseCategories;
    final merged = <String>[...base];
    for (final c in custom) {
      if (!merged.contains(c)) merged.add(c);
    }
    return merged;
  }

  int get totalCumulativeSavings {
    var total = 0;
    for (final arch in _archivedMonths.values) {
      total += arch.income - arch.expense;
    }
    for (final tx in _transactions) {
      total += tx.type == TxType.income ? tx.amount : -tx.amount;
    }
    return total;
  }

  int get _totalTransferredToGoals {
    var sum = 0;
    for (final v in _goalWalletTransfers.values) {
      sum += v;
    }
    return sum;
  }

  /// Liquid cash across all wallets (ready to spend without touching goals).
  int get totalSpendableBalance =>
      totalCumulativeSavings - _totalTransferredToGoals;

  /// Combined total assets: Saldo Siap Pakai (Kantong) + Total Tabungan (Target).
  int get totalWealth => totalSpendableBalance + totalSavedInGoals;

  int walletBalance(String walletName) {
    var total = 0;
    for (final arch in _archivedMonths.values) {
      total += arch.walletDeltas[walletName] ?? 0;
    }
    for (final tx in _transactions) {
      if (tx.wallet != walletName) continue;
      total += tx.type == TxType.income ? tx.amount : -tx.amount;
    }
    total -= _goalWalletTransfers[walletName] ?? 0;
    return total;
  }

  int get totalSavedInGoals {
    var total = 0;
    for (final g in _goals) {
      total += g.savedAmount;
    }
    return total;
  }

  double get limitUsageRatio {
    if (!_settings.limitEnabled || _settings.monthlyLimit <= 0) return 0;
    return currentMonthRecap.expense / _settings.monthlyLimit;
  }

  bool get isOverLimit =>
      _settings.limitEnabled &&
      _settings.monthlyLimit > 0 &&
      currentMonthRecap.expense > _settings.monthlyLimit;

  bool get isNearLimit =>
      _settings.limitEnabled &&
      _settings.monthlyLimit > 0 &&
      !isOverLimit &&
      limitUsageRatio >= 0.8;

  int get remainingMonthlyLimit {
    if (!_settings.limitEnabled || _settings.monthlyLimit <= 0) return 0;
    return _settings.monthlyLimit - currentMonthRecap.expense;
  }

  int get dailyBudgetSuggestion {
    if (!_settings.limitEnabled || remainingMonthlyLimit <= 0) return 0;
    return remainingMonthlyLimit ~/ daysLeftInMonth(now);
  }

  List<String> get availableMonths {
    final months = <String>{currentMonthKey, ..._archivedMonths.keys};
    for (final tx in _transactions) {
      months.add(tx.monthKey);
    }
    final sorted = months.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  MonthlyRecap recapForMonth(String monthKey) {
    final arch = _archivedMonths[monthKey];
    var income = arch?.income ?? 0;
    var expense = arch?.expense ?? 0;
    var count = arch?.txCount ?? 0;
    final byCategory = <String, int>{...?arch?.expenseByCategory};

    for (final tx in _transactions) {
      if (tx.monthKey != monthKey) continue;
      count++;
      if (tx.type == TxType.income) {
        income += tx.amount;
      } else {
        expense += tx.amount;
        byCategory[tx.category] = (byCategory[tx.category] ?? 0) + tx.amount;
      }
    }

    final sortedEntries = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return MonthlyRecap(
      monthKey: monthKey,
      income: income,
      expense: expense,
      txCount: count,
      expenseByCategory: Map<String, int>.fromEntries(sortedEntries),
      hasArchivedHistory: arch != null,
    );
  }

  List<TxItem> transactionsFor({
    String? monthKey,
    TxType? type,
    String? wallet,
    String? query,
  }) {
    final q = query?.trim().toLowerCase() ?? '';
    final result = _transactions.where((tx) {
      if (monthKey != null && tx.monthKey != monthKey) return false;
      if (type != null && tx.type != type) return false;
      if (wallet != null && tx.wallet != wallet) return false;
      if (q.isNotEmpty) {
        final hay =
            '${tx.note} ${tx.category} ${tx.wallet} ${tx.amount}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();
    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  Future<File> _resolveFile() async {
    if (_storageFile != null) return _storageFile!;
    final dir = await getApplicationDocumentsDirectory();
    _storageFile =
        File('${dir.path}${Platform.pathSeparator}saku_tabung_v1.json');
    return _storageFile!;
  }

  Future<void> load() async {
    if (_inMemory) {
      _loaded = true;
      notifyListeners();
      return;
    }
    final file = await _resolveFile();
    _transactions.clear();
    _goals.clear();
    _recurringTemplates.clear();
    _debts.clear();
    _archivedMonths.clear();
    _goalWalletTransfers.clear();
    _settings = const AppSettings();

    if (await file.exists()) {
      try {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _settings = AppSettings.fromJson(decoded['settings']);
          if (decoded['transactions'] is List) {
            for (final item in decoded['transactions'] as List) {
              final tx = TxItem.fromJson(item);
              if (tx != null) _transactions.add(tx);
            }
          }
          if (decoded['goals'] is List) {
            for (final item in decoded['goals'] as List) {
              final goal = SavingGoal.fromJson(item);
              if (goal != null) _goals.add(goal);
            }
          }
          if (decoded['recurringTemplates'] is List) {
            for (final item in decoded['recurringTemplates'] as List) {
              final tpl = RecurringTemplate.fromJson(item);
              if (tpl != null) _recurringTemplates.add(tpl);
            }
          }
          if (decoded['debts'] is List) {
            for (final item in decoded['debts'] as List) {
              final debt = DebtItem.fromJson(item);
              if (debt != null) _debts.add(debt);
            }
          }
          if (decoded['archivedMonths'] is List) {
            for (final item in decoded['archivedMonths'] as List) {
              final arch = ArchivedMonth.fromJson(item);
              if (arch != null) _archivedMonths[arch.monthKey] = arch;
            }
          }
          if (decoded['goalWalletTransfers'] is Map) {
            (decoded['goalWalletTransfers'] as Map).forEach((k, v) {
              if (k is String && v is int && v != 0) {
                final norm = normalizeWalletName(k);
                _goalWalletTransfers[norm] =
                    (_goalWalletTransfers[norm] ?? 0) + v;
              }
            });
          }
        }
      } catch (_) {
        final backup =
            File('${file.path}.corrupt.${now.millisecondsSinceEpoch}');
        try {
          await file.copy(backup.path);
        } catch (_) {}
      }
    }

    // Auto-heal any orphaned phantom goal transfers left behind when no goals remain.
    var mutated = false;
    if (_goals.isEmpty && _goalWalletTransfers.isNotEmpty) {
      _goalWalletTransfers.clear();
      mutated = true;
    }
    final autoRecorded = _runDueRecurringInPlace();
    if (autoRecorded.isNotEmpty) mutated = true;
    final archived = _archivePastMonthsInPlace();
    if (archived > 0) mutated = true;
    _loaded = true;
    notifyListeners();
    if (mutated) {
      await _save();
    }
  }

  int _archivePastMonthsInPlace() {
    if (!_settings.autoArchiveMonthly) return 0;
    final currKey = currentMonthKey;
    final toArchive =
        _transactions.where((tx) => tx.monthKey != currKey).toList();
    if (toArchive.isEmpty) return 0;

    for (final tx in toArchive) {
      final existing = _archivedMonths[tx.monthKey] ??
          ArchivedMonth(
            monthKey: tx.monthKey,
            income: 0,
            expense: 0,
            txCount: 0,
            expenseByCategory: const {},
            walletDeltas: const {},
          );
      _archivedMonths[tx.monthKey] = existing.mergeTx(tx);
    }
    _transactions.removeWhere((tx) => tx.monthKey != currKey);
    return toArchive.length;
  }

  Future<int> runAutoArchiveIfEnabled() async {
    final count = _archivePastMonthsInPlace();
    if (count > 0) {
      notifyListeners();
      await _save();
    }
    return count;
  }

  Future<void> _save() {
    if (_inMemory) return Future<void>.value();
    _saveQueue = _saveQueue.then((_) => _writeSnapshot()).catchError((_) {});
    return _saveQueue;
  }

  List<String> _runDueRecurringInPlace() {
    if (!_settings.recurringEnabled) return const [];
    final currentNow = now;
    final currKey = currentMonthKey;
    final triggered = <String>[];
    for (var i = 0; i < _recurringTemplates.length; i++) {
      final tpl = _recurringTemplates[i];
      if (!tpl.isAutoScheduled) continue;
      if (tpl.lastAutoMonth == currKey) continue;
      final dueDay = tpl.effectiveAutoDay(currentNow.year, currentNow.month);
      if (currentNow.day < dueDay) continue;

      final safeWallet =
          wallets.contains(tpl.wallet) ? tpl.wallet : wallets.first;
      final tx = TxItem(
        id: _nextId('tx'),
        type: tpl.type,
        amount: tpl.amount,
        category: tpl.category,
        note: tpl.note.isNotEmpty ? tpl.note : tpl.name,
        date: currentNow,
        wallet: safeWallet,
      );
      _transactions.add(tx);
      _recurringTemplates[i] = tpl.copyWith(lastAutoMonth: currKey);
      final label = '${tpl.name} (${formatRupiah(tpl.amount)})';
      triggered.add(tpl.name);
      if (!_autoRecurringNotices.contains(label)) {
        _autoRecurringNotices.add(label);
      }
    }
    return triggered;
  }

  /// Checks & executes any auto-scheduled recurring templates whose day has arrived.
  Future<List<String>> runDueRecurringTemplates() async {
    final triggered = _runDueRecurringInPlace();
    if (triggered.isNotEmpty) {
      _archivePastMonthsInPlace();
      notifyListeners();
      await _save();
    }
    return triggered;
  }

  Future<void> _writeSnapshot() async {
    final file = await _resolveFile();
    final payload = jsonEncode({
      'version': 5,
      'settings': _settings.toJson(),
      'transactions': _transactions.map((e) => e.toJson()).toList(),
      'goals': _goals.map((e) => e.toJson()).toList(),
      'recurringTemplates': _recurringTemplates.map((e) => e.toJson()).toList(),
      'debts': _debts.map((e) => e.toJson()).toList(),
      'archivedMonths': _archivedMonths.values.map((e) => e.toJson()).toList(),
      'goalWalletTransfers': _goalWalletTransfers,
    });
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(payload, flush: true);
    if (await file.exists()) {
      await file.delete();
    }
    await tmp.rename(file.path);
  }

  String _nextId(String prefix) {
    _idCounter++;
    return '${prefix}_${now.microsecondsSinceEpoch}_$_idCounter';
  }

  Future<TxItem> addTransaction({
    required TxType type,
    required int amount,
    required String category,
    String? wallet,
    String note = '',
    DateTime? date,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Nominal harus lebih dari 0');
    }
    final cleanCategory = category.trim().isEmpty ? 'Lainnya' : category.trim();
    final chosenWallet =
        (wallet != null && wallet.trim().isNotEmpty) ? wallet.trim() : wallets.first;
    final tx = TxItem(
      id: _nextId('tx'),
      type: type,
      amount: amount,
      category: cleanCategory,
      note: note.trim(),
      date: date ?? now,
      wallet: chosenWallet,
    );
    _transactions.add(tx);
    _archivePastMonthsInPlace();
    notifyListeners();
    await _save();
    return tx;
  }

  Future<void> updateTransaction(TxItem updated) async {
    if (updated.amount <= 0) {
      throw ArgumentError('Nominal harus lebih dari 0');
    }
    final idx = _transactions.indexWhere((tx) => tx.id == updated.id);
    if (idx < 0) return;
    _transactions[idx] = updated.copyWith(
      category:
          updated.category.trim().isEmpty ? 'Lainnya' : updated.category.trim(),
      note: updated.note.trim(),
      wallet: updated.wallet.trim().isEmpty ? wallets.first : updated.wallet.trim(),
    );
    _archivePastMonthsInPlace();
    notifyListeners();
    await _save();
  }

  Future<TxItem?> deleteTransaction(String id) async {
    final idx = _transactions.indexWhere((tx) => tx.id == id);
    if (idx < 0) return null;
    final removed = _transactions.removeAt(idx);
    notifyListeners();
    await _save();
    return removed;
  }

  Future<void> restoreTransaction(TxItem item) async {
    if (_transactions.any((tx) => tx.id == item.id)) return;
    _transactions.add(item);
    notifyListeners();
    await _save();
  }

  // Customizable wallets / income pockets (e.g. Gaji, Uang Saku, Tunai, Bank)
  Future<void> addWallet(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    if (_settings.wallets.any((w) => w.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    _settings = _settings.copyWith(wallets: [..._settings.wallets, clean]);
    notifyListeners();
    await _save();
  }

  Future<void> renameWallet(String oldName, String newName) async {
    final clean = newName.trim();
    if (clean.isEmpty || oldName == clean) return;
    final idx = _settings.wallets.indexOf(oldName);
    if (idx < 0) return;
    // Allow case-only renames (e.g. "cash" -> "Cash") by skipping the wallet itself.
    final hasConflict = _settings.wallets.asMap().entries.any(
          (e) => e.key != idx && e.value.toLowerCase() == clean.toLowerCase(),
        );
    if (hasConflict) return;
    final nextWallets = List<String>.from(_settings.wallets);
    nextWallets[idx] = clean;
    _settings = _settings.copyWith(wallets: nextWallets);

    for (var i = 0; i < _transactions.length; i++) {
      if (_transactions[i].wallet == oldName) {
        _transactions[i] = _transactions[i].copyWith(wallet: clean);
      }
    }
    for (var i = 0; i < _recurringTemplates.length; i++) {
      if (_recurringTemplates[i].wallet == oldName) {
        _recurringTemplates[i] = _recurringTemplates[i].copyWith(wallet: clean);
      }
    }
    for (var i = 0; i < _debts.length; i++) {
      if (_debts[i].wallet == oldName) {
        _debts[i] = _debts[i].copyWith(wallet: clean);
      }
    }
    for (final key in _archivedMonths.keys.toList()) {
      _archivedMonths[key] = _archivedMonths[key]!.renameWallet(oldName, clean);
    }
    if (_goalWalletTransfers.containsKey(oldName)) {
      final moved = _goalWalletTransfers.remove(oldName) ?? 0;
      _goalWalletTransfers[clean] = (_goalWalletTransfers[clean] ?? 0) + moved;
    }

    notifyListeners();
    await _save();
  }

  Future<void> removeWallet(String name) async {
    if (_settings.wallets.length <= 1) return;
    final nextWallets = _settings.wallets.where((w) => w != name).toList();
    if (nextWallets.length == _settings.wallets.length) return;
    final fallback = nextWallets.first;
    _settings = _settings.copyWith(wallets: nextWallets);

    // Migrate historical ledger & transfers into the fallback wallet so visible totals stay balanced.
    for (var i = 0; i < _transactions.length; i++) {
      if (_transactions[i].wallet == name) {
        _transactions[i] = _transactions[i].copyWith(wallet: fallback);
      }
    }
    for (var i = 0; i < _recurringTemplates.length; i++) {
      if (_recurringTemplates[i].wallet == name) {
        _recurringTemplates[i] =
            _recurringTemplates[i].copyWith(wallet: fallback);
      }
    }
    for (var i = 0; i < _debts.length; i++) {
      if (_debts[i].wallet == name) {
        _debts[i] = _debts[i].copyWith(wallet: fallback);
      }
    }
    for (final key in _archivedMonths.keys.toList()) {
      _archivedMonths[key] = _archivedMonths[key]!.renameWallet(name, fallback);
    }
    if (_goalWalletTransfers.containsKey(name)) {
      final moved = _goalWalletTransfers.remove(name) ?? 0;
      _goalWalletTransfers[fallback] =
          (_goalWalletTransfers[fallback] ?? 0) + moved;
    }

    notifyListeners();
    await _save();
  }

  Future<bool> addRecurringTemplate({
    required String name,
    required TxType type,
    required int amount,
    required String category,
    String? wallet,
    String note = '',
    int? autoDay,
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || amount <= 0) {
      throw ArgumentError('Nama dan nominal transaksi rutin wajib valid');
    }
    final safeAutoDay =
        (autoDay != null && autoDay >= 1 && autoDay <= 31) ? autoDay : null;
    final safeWallet =
        (wallet != null && wallet.trim().isNotEmpty) ? wallet.trim() : wallets.first;
    final cleanCategory = category.trim().isEmpty ? 'Lainnya' : category.trim();
    final cleanNote = note.trim().isEmpty ? cleanName : note.trim();

    String? initialLastAuto;
    var executedNow = false;
    if (safeAutoDay != null) {
      final dueDay = safeAutoDay.clamp(1, daysInMonth(now.year, now.month));
      if (now.day == dueDay) {
        _transactions.add(
          TxItem(
            id: _nextId('tx'),
            type: type,
            amount: amount,
            category: cleanCategory,
            note: cleanNote,
            date: now,
            wallet: safeWallet,
          ),
        );
        initialLastAuto = currentMonthKey;
        executedNow = true;
      } else if (now.day > dueDay) {
        // Day already passed this month; schedule automatically starting next month.
        initialLastAuto = currentMonthKey;
      }
    }

    _recurringTemplates.add(
      RecurringTemplate(
        id: _nextId('rec'),
        name: cleanName,
        type: type,
        amount: amount,
        category: cleanCategory,
        wallet: safeWallet,
        note: cleanNote,
        autoDay: safeAutoDay,
        lastAutoMonth: initialLastAuto,
      ),
    );
    notifyListeners();
    await _save();
    return executedNow;
  }

  Future<RecurringTemplate?> deleteRecurringTemplate(String id) async {
    final idx = _recurringTemplates.indexWhere((t) => t.id == id);
    if (idx < 0) return null;
    final removed = _recurringTemplates.removeAt(idx);
    notifyListeners();
    await _save();
    return removed;
  }

  Future<void> restoreRecurringTemplate(RecurringTemplate tpl) async {
    if (_recurringTemplates.any((t) => t.id == tpl.id)) return;
    _recurringTemplates.add(tpl);
    notifyListeners();
    await _save();
  }

  Future<TxItem?> applyRecurringTemplate(String id) async {
    final idx = _recurringTemplates.indexWhere((t) => t.id == id);
    if (idx < 0) return null;
    final tpl = _recurringTemplates[idx];
    final safeWallet =
        wallets.contains(tpl.wallet) ? tpl.wallet : wallets.first;
    return addTransaction(
      type: tpl.type,
      amount: tpl.amount,
      category: tpl.category,
      wallet: safeWallet,
      note: tpl.note.isNotEmpty ? tpl.note : tpl.name,
    );
  }

  Future<void> addCustomCategory(TxType type, String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final existing = categoriesFor(type);
    if (existing.any((c) => c.toLowerCase() == clean.toLowerCase())) return;
    if (type == TxType.income) {
      _settings = _settings.copyWith(
        customIncomeCategories: [..._settings.customIncomeCategories, clean],
      );
    } else {
      _settings = _settings.copyWith(
        customExpenseCategories: [..._settings.customExpenseCategories, clean],
      );
    }
    notifyListeners();
    await _save();
  }

  Future<void> removeCustomCategory(TxType type, String name) async {
    if (type == TxType.income) {
      _settings = _settings.copyWith(
        customIncomeCategories:
            _settings.customIncomeCategories.where((c) => c != name).toList(),
      );
    } else {
      _settings = _settings.copyWith(
        customExpenseCategories:
            _settings.customExpenseCategories.where((c) => c != name).toList(),
      );
    }
    notifyListeners();
    await _save();
  }

  Future<void> addGoal({
    required String name,
    required int targetAmount,
    int initialSaved = 0,
    String? sourceWallet,
    String note = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Nama target wajib diisi');
    }
    if (targetAmount <= 0) {
      throw ArgumentError('Target tabungan harus lebih dari 0');
    }
    final safeInit = initialSaved < 0 ? 0 : initialSaved;
    if (safeInit > 0 && sourceWallet != null && sourceWallet.trim().isNotEmpty) {
      final w = sourceWallet.trim();
      _goalWalletTransfers[w] = (_goalWalletTransfers[w] ?? 0) + safeInit;
    }
    _goals.add(
      SavingGoal(
        id: _nextId('goal'),
        name: cleanName,
        targetAmount: targetAmount,
        savedAmount: safeInit,
        note: note.trim(),
      ),
    );
    notifyListeners();
    await _save();
  }

  Future<void> updateGoal({
    required String id,
    required String name,
    required int targetAmount,
    String note = '',
  }) async {
    final cleanName = name.trim();
    if (cleanName.isEmpty || targetAmount <= 0) {
      throw ArgumentError('Nama dan nominal target wajib valid');
    }
    final idx = _goals.indexWhere((g) => g.id == id);
    if (idx < 0) return;
    _goals[idx] = _goals[idx].copyWith(
      name: cleanName,
      targetAmount: targetAmount,
      note: note.trim(),
    );
    notifyListeners();
    await _save();
  }

  Future<void> adjustGoalAmount(
    String id,
    int delta, {
    String? wallet,
  }) async {
    if (delta == 0) return;
    final idx = _goals.indexWhere((g) => g.id == id);
    if (idx < 0) return;
    final current = _goals[idx].savedAmount;
    final next = (current + delta).clamp(0, 1 << 50);
    final actualDelta = next - current;
    if (actualDelta == 0) return;

    _goals[idx] = _goals[idx].copyWith(savedAmount: next);
    final targetWallet =
        (wallet != null && wallet.trim().isNotEmpty) ? wallet.trim() : wallets.first;
    _goalWalletTransfers[targetWallet] =
        (_goalWalletTransfers[targetWallet] ?? 0) + actualDelta;

    notifyListeners();
    await _save();
  }

  Future<void> deleteGoal(String id) async {
    final idx = _goals.indexWhere((g) => g.id == id);
    if (idx < 0) return;
    final removed = _goals.removeAt(idx);
    if (_goals.isEmpty) {
      // No goals left -> release all earmarked transfers cleanly so zero phantom balance remains.
      _goalWalletTransfers.clear();
    } else if (removed.savedAmount > 0 && _totalTransferredToGoals > 0) {
      // Refund up to actual tracked transfers (prevents phantom money on legacy pre-v4 goals).
      var leftToRefund = removed.savedAmount.clamp(0, _totalTransferredToGoals);
      for (final key in _goalWalletTransfers.keys.toList()) {
        if (leftToRefund <= 0) break;
        final held = _goalWalletTransfers[key] ?? 0;
        if (held <= 0) continue;
        final take = leftToRefund < held ? leftToRefund : held;
        final next = held - take;
        if (next == 0) {
          _goalWalletTransfers.remove(key);
        } else {
          _goalWalletTransfers[key] = next;
        }
        leftToRefund -= take;
      }
      if (leftToRefund > 0) {
        final dest = wallets.first;
        _goalWalletTransfers[dest] =
            (_goalWalletTransfers[dest] ?? 0) - leftToRefund;
      }
    }
    notifyListeners();
    await _save();
  }

  // Utang & Piutang (Debts & Receivables)
  Future<DebtItem> addDebt({
    required DebtType type,
    required String person,
    required int amount,
    String? wallet,
    String note = '',
    DateTime? dueDate,
    bool syncWallet = true,
  }) async {
    final cleanPerson = person.trim();
    if (cleanPerson.isEmpty || amount <= 0) {
      throw ArgumentError('Nama dan nominal utang/piutang wajib valid');
    }
    final chosenWallet =
        (wallet != null && wallet.trim().isNotEmpty) ? wallet.trim() : wallets.first;
    final cleanNote = note.trim();
    final item = DebtItem(
      id: _nextId('debt'),
      type: type,
      person: cleanPerson,
      amount: amount,
      wallet: chosenWallet,
      note: cleanNote,
      createdAt: now,
      dueDate: dueDate,
    );
    _debts.insert(0, item);

    if (syncWallet) {
      // Utang (borrowing money) adds cash to wallet; Piutang (lending money) deducts cash from wallet.
      _transactions.add(
        TxItem(
          id: _nextId('tx'),
          type: type == DebtType.payable ? TxType.income : TxType.expense,
          amount: amount,
          category: type.label,
          note: cleanNote.isNotEmpty
              ? '${type.label} · $cleanPerson ($cleanNote)'
              : '${type.label} · $cleanPerson',
          date: now,
          wallet: chosenWallet,
        ),
      );
    }
    notifyListeners();
    await _save();
    return item;
  }

  Future<void> payDebt(
    String id,
    int payAmount, {
    String? wallet,
    bool syncWallet = true,
  }) async {
    if (payAmount <= 0) return;
    final idx = _debts.indexWhere((d) => d.id == id);
    if (idx < 0) return;
    final current = _debts[idx];
    final actual = payAmount.clamp(0, current.remaining);
    if (actual <= 0) return;

    _debts[idx] = current.copyWith(paidAmount: current.paidAmount + actual);

    if (syncWallet) {
      final chosenWallet = (wallet != null && wallet.trim().isNotEmpty)
          ? wallet.trim()
          : (wallets.contains(current.wallet) ? current.wallet : wallets.first);
      // Paying off Utang deducts cash; collecting Piutang adds cash back to wallet.
      final isPayable = current.type == DebtType.payable;
      _transactions.add(
        TxItem(
          id: _nextId('tx'),
          type: isPayable ? TxType.expense : TxType.income,
          amount: actual,
          category: isPayable ? 'Bayar Utang' : 'Pelunasan Piutang',
          note: '${isPayable ? 'Bayar utang ke' : 'Terima piutang dari'} ${current.person}',
          date: now,
          wallet: chosenWallet,
        ),
      );
    }
    notifyListeners();
    await _save();
  }

  Future<DebtItem?> deleteDebt(String id) async {
    final idx = _debts.indexWhere((d) => d.id == id);
    if (idx < 0) return null;
    final removed = _debts.removeAt(idx);
    notifyListeners();
    await _save();
    return removed;
  }

  Future<void> restoreDebt(DebtItem item) async {
    if (_debts.any((d) => d.id == item.id)) return;
    _debts.insert(0, item);
    notifyListeners();
    await _save();
  }

  /// Completely clears financial records (transactions, archive, goals, debts) while keeping theme & wallets.
  Future<void> resetAllData() async {
    _transactions.clear();
    _goals.clear();
    _debts.clear();
    _archivedMonths.clear();
    _goalWalletTransfers.clear();
    _settings = _settings.copyWith(limitEnabled: false, monthlyLimit: 0);
    notifyListeners();
    await _save();
  }

  Future<void> setThemeMode(AppThemeMode mode) async {
    if (_settings.themeMode == mode) return;
    _settings = _settings.copyWith(themeMode: mode);
    notifyListeners();
    await _save();
  }

  Future<void> setHideBalance(bool hidden) async {
    if (_settings.hideBalance == hidden) return;
    _settings = _settings.copyWith(hideBalance: hidden);
    notifyListeners();
    await _save();
  }

  Future<void> setFontScale(FontScaleOption scale) async {
    if (_settings.fontScale == scale) return;
    _settings = _settings.copyWith(fontScale: scale);
    notifyListeners();
    await _save();
  }

  Future<int> setAutoArchiveMonthly(bool enabled) async {
    _settings = _settings.copyWith(autoArchiveMonthly: enabled);
    final archivedCount = enabled ? _archivePastMonthsInPlace() : 0;
    notifyListeners();
    await _save();
    return archivedCount;
  }

  Future<void> setRecurringEnabled(bool enabled) async {
    if (_settings.recurringEnabled == enabled) return;
    _settings = _settings.copyWith(recurringEnabled: enabled);
    notifyListeners();
    await _save();
  }

  Future<void> setReminder({bool? enabled, int? hour, int? minute}) async {
    _settings = _settings.copyWith(
      reminderEnabled: enabled ?? _settings.reminderEnabled,
      reminderHour: hour ?? _settings.reminderHour,
      reminderMinute: minute ?? _settings.reminderMinute,
    );
    notifyListeners();
    await _save();
  }

  Future<void> setSpendingLimit({bool? enabled, int? monthlyLimit}) async {
    final nextLimit = (monthlyLimit != null && monthlyLimit >= 0)
        ? monthlyLimit
        : _settings.monthlyLimit;
    _settings = _settings.copyWith(
      limitEnabled: enabled ?? _settings.limitEnabled,
      monthlyLimit: nextLimit,
    );
    notifyListeners();
    await _save();
  }
}
