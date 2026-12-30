enum AppThemeMode {
  sageMint('Sage Mint', true),
  lightClean('Light Clean', false),
  voltLime('Volt Lime', true),
  cute('Cute', true);

  const AppThemeMode(this.label, this.isSpecial);
  final String label;
  final bool isSpecial;

  static AppThemeMode fromName(String? value) {
    switch (value) {
      case 'sageMint':
        return AppThemeMode.sageMint;
      case 'lightClean':
      case 'minimalism':
      case 'handDrawn':
      case 'aurora':
      case 'glassmorphism':
      case 'neoBrutal':
      case 'cartoon':
      case 'rimuru':
      case 'slime':
      case 'slimeAnime':
        return AppThemeMode.lightClean;
      case 'voltLime':
      case 'antigravity':
      case 'pixelArt':
      case 'cyber':
      case 'anime':
      case 'retro':
      case 'blocky':
        return AppThemeMode.voltLime;
      case 'cute':
      case 'kawaii':
      case 'cuteFull':
      case 'playful':
      case 'clay':
      case 'claymorphism':
        return AppThemeMode.cute;
      default:
        return AppThemeMode.sageMint;
    }
  }
}

enum FontScaleOption {
  small('Kecil', 0.9),
  normal('Normal', 1.0),
  large('Besar', 1.14);

  const FontScaleOption(this.label, this.factor);
  final String label;
  final double factor;

  static FontScaleOption fromName(String? value) {
    return FontScaleOption.values.firstWhere(
      (e) => e.name == value,
      orElse: () => FontScaleOption.normal,
    );
  }
}

enum TxType {
  income('Pemasukan'),
  expense('Pengeluaran');

  const TxType(this.label);
  final String label;

  static TxType fromName(String? value) {
    return value == TxType.income.name ? TxType.income : TxType.expense;
  }
}

const List<String> defaultWallets = [
  'Tunai',
  'Bank',
  'E-Wallet',
];

const List<String> expenseCategories = [
  'Makan & Minum',
  'Transport',
  'Belanja',
  'Tagihan',
  'Kuliah',
  'Hiburan',
  'Kesehatan',
  'Lainnya',
];

const List<String> incomeCategories = [
  'Uang Saku',
  'Gaji',
  'Freelance',
  'Bonus',
  'Hadiah',
  'Lainnya',
];

/// Normalizes legacy enum wallet keys ('tunai', 'bank', 'ewallet') to labels.
String normalizeWalletName(String? raw) {
  final clean = raw?.trim() ?? '';
  if (clean.isEmpty) return defaultWallets.first;
  switch (clean.toLowerCase()) {
    case 'tunai':
      return 'Tunai';
    case 'bank':
      return 'Bank';
    case 'ewallet':
    case 'e-wallet':
      return 'E-Wallet';
    default:
      return clean;
  }
}

class TxItem {
  const TxItem({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
    this.wallet = 'Tunai',
  });

  final String id;
  final TxType type;
  final int amount;
  final String category;
  final String note;
  final DateTime date;
  final String wallet;

  String get monthKey => monthKeyOf(date);

  TxItem copyWith({
    TxType? type,
    int? amount,
    String? category,
    String? note,
    DateTime? date,
    String? wallet,
  }) {
    return TxItem(
      id: id,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      category: category ?? this.category,
      note: note ?? this.note,
      date: date ?? this.date,
      wallet: wallet ?? this.wallet,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'category': category,
        'note': note,
        'date': date.toIso8601String(),
        'wallet': wallet,
      };

  static TxItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final amount = raw['amount'];
    final dateStr = raw['date'];
    if (amount is! int || amount <= 0 || dateStr is! String) return null;
    final parsedDate = DateTime.tryParse(dateStr);
    if (parsedDate == null) return null;
    return TxItem(
      id: (raw['id'] as String?) ?? '${parsedDate.microsecondsSinceEpoch}',
      type: TxType.fromName(raw['type'] as String?),
      amount: amount,
      category: (raw['category'] as String?)?.trim().isNotEmpty == true
          ? (raw['category'] as String).trim()
          : 'Lainnya',
      note: (raw['note'] as String?) ?? '',
      date: parsedDate,
      wallet: normalizeWalletName(raw['wallet'] as String?),
    );
  }
}

class RecurringTemplate {
  const RecurringTemplate({
    required this.id,
    required this.name,
    required this.type,
    required this.amount,
    required this.category,
    this.wallet = 'Tunai',
    this.note = '',
    this.autoDay,
    this.lastAutoMonth,
  });

  final String id;
  final String name;
  final TxType type;
  final int amount;
  final String category;
  final String wallet;
  final String note;

  /// Optional day of month (1..31) for automatic monthly execution. Null = manual 1-tap.
  final int? autoDay;

  /// Last monthKey ('YYYY-MM') when this template was auto-executed.
  final String? lastAutoMonth;

  bool get isAutoScheduled => autoDay != null && autoDay! >= 1 && autoDay! <= 31;

  /// Effective execution day for [year]/[month], clamped to the last day of shorter months (e.g. Feb 28/29).
  int effectiveAutoDay(int year, int month) {
    final maxDay = daysInMonth(year, month);
    return (autoDay ?? 1).clamp(1, maxDay);
  }

  RecurringTemplate copyWith({
    String? wallet,
    int? autoDay,
    bool clearAutoDay = false,
    String? lastAutoMonth,
  }) {
    return RecurringTemplate(
      id: id,
      name: name,
      type: type,
      amount: amount,
      category: category,
      wallet: wallet ?? this.wallet,
      note: note,
      autoDay: clearAutoDay ? null : (autoDay ?? this.autoDay),
      lastAutoMonth: lastAutoMonth ?? this.lastAutoMonth,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'amount': amount,
        'category': category,
        'wallet': wallet,
        'note': note,
        if (autoDay != null) 'autoDay': autoDay,
        if (lastAutoMonth != null) 'lastAutoMonth': lastAutoMonth,
      };

  static RecurringTemplate? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final name = (raw['name'] as String?)?.trim() ?? '';
    final amount = raw['amount'];
    if (name.isEmpty || amount is! int || amount <= 0) return null;
    final rawAutoDay = raw['autoDay'];
    final safeAutoDay =
        (rawAutoDay is int && rawAutoDay >= 1 && rawAutoDay <= 31)
            ? rawAutoDay
            : null;
    return RecurringTemplate(
      id: (raw['id'] as String?) ?? name,
      name: name,
      type: TxType.fromName(raw['type'] as String?),
      amount: amount,
      category: (raw['category'] as String?)?.trim().isNotEmpty == true
          ? (raw['category'] as String).trim()
          : 'Lainnya',
      wallet: normalizeWalletName(raw['wallet'] as String?),
      note: (raw['note'] as String?) ?? '',
      autoDay: safeAutoDay,
      lastAutoMonth: raw['lastAutoMonth'] as String?,
    );
  }
}

enum DebtType {
  payable('Utang'),
  receivable('Piutang');

  const DebtType(this.label);
  final String label;

  static DebtType fromName(String? value) {
    return value == DebtType.receivable.name
        ? DebtType.receivable
        : DebtType.payable;
  }
}

class DebtItem {
  const DebtItem({
    required this.id,
    required this.type,
    required this.person,
    required this.amount,
    this.paidAmount = 0,
    this.wallet = 'Tunai',
    this.note = '',
    required this.createdAt,
    this.dueDate,
  });

  final String id;
  final DebtType type;
  final String person;
  final int amount;
  final int paidAmount;
  final String wallet;
  final String note;
  final DateTime createdAt;
  final DateTime? dueDate;

  int get remaining => paidAmount >= amount ? 0 : amount - paidAmount;
  bool get isSettled => amount > 0 && paidAmount >= amount;
  double get progress =>
      amount <= 0 ? 0 : (paidAmount / amount).clamp(0.0, 1.0);

  DebtItem copyWith({
    DebtType? type,
    String? person,
    int? amount,
    int? paidAmount,
    String? wallet,
    String? note,
    DateTime? dueDate,
    bool clearDueDate = false,
  }) {
    return DebtItem(
      id: id,
      type: type ?? this.type,
      person: person ?? this.person,
      amount: amount ?? this.amount,
      paidAmount: paidAmount ?? this.paidAmount,
      wallet: wallet ?? this.wallet,
      note: note ?? this.note,
      createdAt: createdAt,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'person': person,
        'amount': amount,
        'paidAmount': paidAmount,
        'wallet': wallet,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        if (dueDate != null) 'dueDate': dueDate!.toIso8601String(),
      };

  static DebtItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final person = (raw['person'] as String?)?.trim() ?? '';
    final amount = raw['amount'];
    if (person.isEmpty || amount is! int || amount <= 0) return null;
    final created =
        DateTime.tryParse((raw['createdAt'] as String?) ?? '') ?? DateTime.now();
    final due = raw['dueDate'] is String
        ? DateTime.tryParse(raw['dueDate'] as String)
        : null;
    final paid = raw['paidAmount'];
    return DebtItem(
      id: (raw['id'] as String?) ?? '${created.microsecondsSinceEpoch}',
      type: DebtType.fromName(raw['type'] as String?),
      person: person,
      amount: amount,
      paidAmount: (paid is int && paid >= 0) ? paid.clamp(0, amount) : 0,
      wallet: normalizeWalletName(raw['wallet'] as String?),
      note: (raw['note'] as String?) ?? '',
      createdAt: created,
      dueDate: due,
    );
  }
}

class ArchivedMonth {
  const ArchivedMonth({
    required this.monthKey,
    required this.income,
    required this.expense,
    required this.txCount,
    required this.expenseByCategory,
    required this.walletDeltas,
  });

  final String monthKey;
  final int income;
  final int expense;
  final int txCount;
  final Map<String, int> expenseByCategory;
  final Map<String, int> walletDeltas;

  ArchivedMonth mergeTx(TxItem tx) {
    final nextByCat = Map<String, int>.from(expenseByCategory);
    final nextWallets = Map<String, int>.from(walletDeltas);
    final delta = tx.type == TxType.income ? tx.amount : -tx.amount;
    nextWallets[tx.wallet] = (nextWallets[tx.wallet] ?? 0) + delta;
    if (tx.type == TxType.expense) {
      nextByCat[tx.category] = (nextByCat[tx.category] ?? 0) + tx.amount;
    }
    return ArchivedMonth(
      monthKey: monthKey,
      income: income + (tx.type == TxType.income ? tx.amount : 0),
      expense: expense + (tx.type == TxType.expense ? tx.amount : 0),
      txCount: txCount + 1,
      expenseByCategory: nextByCat,
      walletDeltas: nextWallets,
    );
  }

  ArchivedMonth renameWallet(String oldName, String newName) {
    if (!walletDeltas.containsKey(oldName)) return this;
    final next = Map<String, int>.from(walletDeltas);
    final moved = next.remove(oldName) ?? 0;
    next[newName] = (next[newName] ?? 0) + moved;
    return ArchivedMonth(
      monthKey: monthKey,
      income: income,
      expense: expense,
      txCount: txCount,
      expenseByCategory: expenseByCategory,
      walletDeltas: next,
    );
  }

  Map<String, dynamic> toJson() => {
        'monthKey': monthKey,
        'income': income,
        'expense': expense,
        'txCount': txCount,
        'expenseByCategory': expenseByCategory,
        'walletDeltas': walletDeltas,
      };

  static ArchivedMonth? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final key = raw['monthKey'];
    if (key is! String || key.isEmpty) return null;
    final byCat = <String, int>{};
    if (raw['expenseByCategory'] is Map) {
      (raw['expenseByCategory'] as Map).forEach((k, v) {
        if (k is String && v is int && v > 0) byCat[k] = v;
      });
    }
    final wallets = <String, int>{};
    if (raw['walletDeltas'] is Map) {
      (raw['walletDeltas'] as Map).forEach((k, v) {
        if (k is String && v is int) {
          final norm = normalizeWalletName(k);
          wallets[norm] = (wallets[norm] ?? 0) + v;
        }
      });
    }
    return ArchivedMonth(
      monthKey: key,
      income: raw['income'] is int ? raw['income'] as int : 0,
      expense: raw['expense'] is int ? raw['expense'] as int : 0,
      txCount: raw['txCount'] is int ? raw['txCount'] as int : 0,
      expenseByCategory: byCat,
      walletDeltas: wallets,
    );
  }
}

class SavingGoal {
  const SavingGoal({
    required this.id,
    required this.name,
    required this.targetAmount,
    required this.savedAmount,
    this.note = '',
  });

  final String id;
  final String name;
  final int targetAmount;
  final int savedAmount;
  final String note;

  double get progress =>
      targetAmount <= 0 ? 0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  int get remaining =>
      savedAmount >= targetAmount ? 0 : targetAmount - savedAmount;

  bool get isCompleted => targetAmount > 0 && savedAmount >= targetAmount;

  SavingGoal copyWith({
    String? name,
    int? targetAmount,
    int? savedAmount,
    String? note,
  }) {
    return SavingGoal(
      id: id,
      name: name ?? this.name,
      targetAmount: targetAmount ?? this.targetAmount,
      savedAmount: savedAmount ?? this.savedAmount,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'targetAmount': targetAmount,
        'savedAmount': savedAmount,
        'note': note,
      };

  static SavingGoal? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final name = (raw['name'] as String?)?.trim() ?? '';
    final target = raw['targetAmount'];
    final saved = raw['savedAmount'];
    if (name.isEmpty || target is! int || target <= 0) return null;
    return SavingGoal(
      id: (raw['id'] as String?) ?? name,
      name: name,
      targetAmount: target,
      savedAmount: (saved is int && saved >= 0) ? saved : 0,
      note: (raw['note'] as String?) ?? '',
    );
  }
}

class AppSettings {
  const AppSettings({
    this.themeMode = AppThemeMode.sageMint,
    this.limitEnabled = false,
    this.monthlyLimit = 0,
    this.hideBalance = false,
    this.fontScale = FontScaleOption.normal,
    this.autoArchiveMonthly = false,
    this.recurringEnabled = true,
    this.reminderEnabled = false,
    this.reminderHour = 21,
    this.reminderMinute = 0,
    this.wallets = defaultWallets,
    this.customExpenseCategories = const [],
    this.customIncomeCategories = const [],
  });

  final AppThemeMode themeMode;
  final bool limitEnabled;
  final int monthlyLimit;
  final bool hideBalance;
  final FontScaleOption fontScale;
  final bool autoArchiveMonthly;
  final bool recurringEnabled;
  final bool reminderEnabled;
  final int reminderHour;
  final int reminderMinute;
  final List<String> wallets;
  final List<String> customExpenseCategories;
  final List<String> customIncomeCategories;

  AppSettings copyWith({
    AppThemeMode? themeMode,
    bool? limitEnabled,
    int? monthlyLimit,
    bool? hideBalance,
    FontScaleOption? fontScale,
    bool? autoArchiveMonthly,
    bool? recurringEnabled,
    bool? reminderEnabled,
    int? reminderHour,
    int? reminderMinute,
    List<String>? wallets,
    List<String>? customExpenseCategories,
    List<String>? customIncomeCategories,
  }) {
    return AppSettings(
      themeMode: themeMode ?? this.themeMode,
      limitEnabled: limitEnabled ?? this.limitEnabled,
      monthlyLimit: monthlyLimit ?? this.monthlyLimit,
      hideBalance: hideBalance ?? this.hideBalance,
      fontScale: fontScale ?? this.fontScale,
      autoArchiveMonthly: autoArchiveMonthly ?? this.autoArchiveMonthly,
      recurringEnabled: recurringEnabled ?? this.recurringEnabled,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderHour: reminderHour ?? this.reminderHour,
      reminderMinute: reminderMinute ?? this.reminderMinute,
      wallets: wallets ?? this.wallets,
      customExpenseCategories:
          customExpenseCategories ?? this.customExpenseCategories,
      customIncomeCategories:
          customIncomeCategories ?? this.customIncomeCategories,
    );
  }

  Map<String, dynamic> toJson() => {
        'themeMode': themeMode.name,
        'limitEnabled': limitEnabled,
        'monthlyLimit': monthlyLimit,
        'hideBalance': hideBalance,
        'fontScale': fontScale.name,
        'autoArchiveMonthly': autoArchiveMonthly,
        'recurringEnabled': recurringEnabled,
        'reminderEnabled': reminderEnabled,
        'reminderHour': reminderHour,
        'reminderMinute': reminderMinute,
        'wallets': wallets,
        'customExpenseCategories': customExpenseCategories,
        'customIncomeCategories': customIncomeCategories,
      };

  static List<String> _parseStringList(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toSet()
        .toList();
  }

  static AppSettings fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return const AppSettings();
    final limit = raw['monthlyLimit'];
    final hour = raw['reminderHour'];
    final minute = raw['reminderMinute'];
    final parsedWallets = _parseStringList(raw['wallets']);
    return AppSettings(
      themeMode: AppThemeMode.fromName(raw['themeMode'] as String?),
      limitEnabled: raw['limitEnabled'] == true,
      monthlyLimit: (limit is int && limit >= 0) ? limit : 0,
      hideBalance: raw['hideBalance'] == true,
      fontScale: FontScaleOption.fromName(raw['fontScale'] as String?),
      autoArchiveMonthly: raw['autoArchiveMonthly'] == true,
      recurringEnabled: raw['recurringEnabled'] != false,
      reminderEnabled: raw['reminderEnabled'] == true,
      reminderHour: (hour is int && hour >= 0 && hour <= 23) ? hour : 21,
      reminderMinute:
          (minute is int && minute >= 0 && minute <= 59) ? minute : 0,
      wallets: parsedWallets.isNotEmpty ? parsedWallets : defaultWallets,
      customExpenseCategories: _parseStringList(raw['customExpenseCategories']),
      customIncomeCategories: _parseStringList(raw['customIncomeCategories']),
    );
  }
}

class MonthlyRecap {
  const MonthlyRecap({
    required this.monthKey,
    required this.income,
    required this.expense,
    required this.txCount,
    required this.expenseByCategory,
    this.hasArchivedHistory = false,
  });

  final String monthKey;
  final int income;
  final int expense;
  final int txCount;
  final Map<String, int> expenseByCategory;
  final bool hasArchivedHistory;

  int get netSaving => income - expense;

  double get savingRate {
    if (income <= 0) return 0;
    return ((netSaving / income) * 100).clamp(-999.0, 100.0);
  }
}

String monthKeyOf(DateTime date) {
  final m = date.month.toString().padLeft(2, '0');
  return '${date.year}-$m';
}

const List<String> _indonesianMonths = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String formatMonthLabel(String monthKey) {
  final parts = monthKey.split('-');
  if (parts.length != 2) return monthKey;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  if (year == null || month == null || month < 1 || month > 12) {
    return monthKey;
  }
  return '${_indonesianMonths[month - 1]} $year';
}

String formatShortDate(DateTime date) {
  final monthShort = _indonesianMonths[date.month - 1].substring(0, 3);
  return '${date.day} $monthShort ${date.year}';
}

String formatTimeLabel(int hour, int minute) {
  return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
}

String formatRupiah(int amount, {bool showPlus = false}) {
  final isNegative = amount < 0;
  final digits = formatRupiahDigits(amount);
  final prefix = isNegative
      ? '-Rp '
      : (showPlus && amount > 0 ? '+Rp ' : 'Rp ');
  return '$prefix$digits';
}

String formatDisplayMoney(
  int amount, {
  required bool hidden,
  bool showPlus = false,
}) {
  if (hidden) return 'Rp ••••••';
  return formatRupiah(amount, showPlus: showPlus);
}

int parseRupiahInput(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}

int daysLeftInMonth(DateTime date) {
  final nextMonth = DateTime(date.year, date.month + 1, 1);
  final lastDay = nextMonth.subtract(const Duration(days: 1)).day;
  return (lastDay - date.day + 1).clamp(1, 31);
}

String formatRupiahDigits(int amount) {
  final digits = amount.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    buf.write(digits[i]);
    if (posFromRight > 1 && posFromRight % 3 == 1) {
      buf.write('.');
    }
  }
  return buf.toString();
}

String formatRupiahShort(int amount) {
  final sign = amount < 0 ? '-' : '';
  final abs = amount.abs();
  if (abs >= 1000000000) {
    final v = (abs / 1000000000).toStringAsFixed(abs % 1000000000 == 0 ? 0 : 1);
    return '$sign${v.replaceAll('.', ',')}M';
  }
  if (abs >= 1000000) {
    final v = (abs / 1000000).toStringAsFixed(abs % 1000000 == 0 ? 0 : 1);
    return '$sign${v.replaceAll('.', ',')}jt';
  }
  if (abs >= 1000) {
    final v = (abs / 1000).toStringAsFixed(0);
    return '$sign${v}rb';
  }
  return '$sign$abs';
}

String formatRupiahReadable(int amount) {
  if (amount <= 0) return 'Rp 0';
  if (amount >= 1000000000) {
    final v = (amount / 1000000000)
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '${v.replaceAll('.', ',')} miliar';
  }
  if (amount >= 1000000) {
    final v = (amount / 1000000)
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '${v.replaceAll('.', ',')} juta';
  }
  if (amount >= 1000) {
    final v = (amount / 1000)
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '${v.replaceAll('.', ',')} ribu';
  }
  return '$amount rupiah';
}

String shortMonthName(String monthKey) {
  final parts = monthKey.split('-');
  if (parts.length != 2) return monthKey;
  final m = int.tryParse(parts[1]);
  if (m == null || m < 1 || m > 12) return monthKey;
  return _indonesianMonths[m - 1].substring(0, 3);
}

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;
