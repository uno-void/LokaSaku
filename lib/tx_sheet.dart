import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'models.dart';
import 'receipt_parser.dart';
import 'store.dart';
import 'theme_kit.dart';

/// Shared horizontal wallet picker (clean pills, NO dropdowns, NO checkmarks).
class _WalletPickerRow extends StatelessWidget {
  const _WalletPickerRow({
    required this.palette,
    required this.wallets,
    required this.selected,
    required this.onSelect,
  });

  final AppPalette palette;
  final List<String> wallets;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < wallets.length; i++) ...[
              ColorSelectPill(
                palette: palette,
                icon: iconForWallet(wallets[i]),
                label: wallets[i],
                selected: selected == wallets[i],
                compact: true,
                onTap: () => onSelect(wallets[i]),
              ),
              if (i < wallets.length - 1) const SizedBox(width: 8),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shared neat 2-row horizontal category picker (NO dropdowns, NO checkmarks).
class _CategoryTwoRowPicker extends StatelessWidget {
  const _CategoryTwoRowPicker({
    required this.palette,
    required this.type,
    required this.categories,
    required this.selected,
    required this.onSelect,
  });

  final AppPalette palette;
  final TxType type;
  final List<String> categories;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final half = (categories.length / 2).ceil();
    final row1 = categories.sublist(0, half);
    final row2 = categories.sublist(half);
    final tone = type == TxType.income ? palette.income : palette.expense;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: palette.background.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border.withValues(alpha: 0.7)),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                for (var i = 0; i < row1.length; i++) ...[
                  ColorSelectPill(
                    palette: palette,
                    icon: iconForCategory(row1[i], type),
                    label: row1[i],
                    selected: selected == row1[i],
                    activeColor: tone,
                    compact: true,
                    onTap: () => onSelect(row1[i]),
                  ),
                  if (i < row1.length - 1) const SizedBox(width: 8),
                ],
              ],
            ),
            if (row2.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 0; i < row2.length; i++) ...[
                    ColorSelectPill(
                      palette: palette,
                      icon: iconForCategory(row2[i], type),
                      label: row2[i],
                      selected: selected == row2[i],
                      activeColor: tone,
                      compact: true,
                      onTap: () => onSelect(row2[i]),
                    ),
                    if (i < row2.length - 1) const SizedBox(width: 8),
                  ],
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> showAddTransactionSheet(
  BuildContext context,
  FinanceStore store,
  AppPalette palette, {
  TxType initialType = TxType.expense,
  TxItem? editing,
  ImageSource? autoScanSource,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(palette.radius)),
    ),
    builder: (ctx) => _AddTransactionSheet(
      store: store,
      palette: palette,
      initialType: editing?.type ?? initialType,
      editing: editing,
      autoScanSource: autoScanSource,
    ),
  );
}

class _AddTransactionSheet extends StatefulWidget {
  const _AddTransactionSheet({
    required this.store,
    required this.palette,
    required this.initialType,
    this.editing,
    this.autoScanSource,
  });

  final FinanceStore store;
  final AppPalette palette;
  final TxType initialType;
  final TxItem? editing;
  final ImageSource? autoScanSource;

  @override
  State<_AddTransactionSheet> createState() => _AddTransactionSheetState();
}

class _AddTransactionSheetState extends State<_AddTransactionSheet> {
  late TxType _type;
  late String _wallet;
  late String _category;
  late DateTime _date;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  bool _scanning = false;
  String? _scanFeedback;
  String? _error;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _type = e?.type ?? widget.initialType;
    final wallets = widget.store.wallets;
    _wallet =
        (e != null && wallets.contains(e.wallet)) ? e.wallet : wallets.first;
    final cats = widget.store.categoriesFor(_type);
    _category =
        (e != null && cats.contains(e.category)) ? e.category : cats.first;
    _date = e?.date ?? widget.store.now;
    _amountCtrl = TextEditingController(
      text: e != null ? formatRupiahDigits(e.amount) : '',
    );
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    if (widget.autoScanSource != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scanReceipt(widget.autoScanSource!);
      });
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _switchType(TxType next) {
    if (_type == next) return;
    setState(() {
      _type = next;
      _category = widget.store.categoriesFor(next).first;
      _error = null;
    });
  }

  void _addQuickAmount(int delta) {
    final current = parseRupiahInput(_amountCtrl.text);
    _amountCtrl.text = formatRupiahDigits(current + delta);
    setState(() => _error = null);
  }

  Future<void> _addCustomCategoryInline() async {
    final ctrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.palette.surface,
        title: Text('Kategori ${_type.label} Baru'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama kategori',
            hintText: 'Contoh: Skripsi / Hobi',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Tambah'),
          ),
        ],
      ),
    );
    if (added != null && added.isNotEmpty) {
      await widget.store.addCustomCategory(_type, added);
      if (mounted) setState(() => _category = added);
    }
  }

  Future<void> _scanReceipt(ImageSource source) async {
    setState(() {
      _scanning = true;
      _scanFeedback = null;
      _error = null;
    });
    try {
      final result = await scanReceiptOffline(source);
      if (!mounted) return;
      if (result == null) {
        setState(() => _scanning = false);
        return;
      }
      setState(() {
        _type = TxType.expense;
        if (result.amount != null) {
          _amountCtrl.text = formatRupiahDigits(result.amount!);
        }
        if (result.merchant.isNotEmpty) {
          _noteCtrl.text = result.merchant;
        }
        final cats = widget.store.categoriesFor(TxType.expense);
        if (cats.contains(result.suggestedCategory)) {
          _category = result.suggestedCategory;
        }
        _scanFeedback = result.amount != null
            ? 'Terbaca: ${formatRupiah(result.amount!)} (${result.merchant})'
            : 'Nominal total belum ketemu, silakan isi manual.';
        _scanning = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanFeedback = 'Gagal membaca struk ($e)';
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() {
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        );
      });
    }
  }

  Future<void> _submit() async {
    final amount = parseRupiahInput(_amountCtrl.text);
    if (amount <= 0) {
      setState(() => _error = 'Isi nominal lebih dari Rp 0');
      return;
    }
    if (_isEditing) {
      await widget.store.updateTransaction(
        widget.editing!.copyWith(
          type: _type,
          amount: amount,
          category: _category,
          wallet: _wallet,
          note: _noteCtrl.text,
          date: _date,
        ),
      );
    } else {
      await widget.store.addTransaction(
        type: _type,
        amount: amount,
        category: _category,
        wallet: _wallet,
        note: _noteCtrl.text,
        date: _date,
      );
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final wallets = widget.store.wallets;
    if (!wallets.contains(_wallet)) _wallet = wallets.first;
    final categories = widget.store.categoriesFor(_type);
    if (!categories.contains(_category)) _category = categories.first;
    final typedAmount = parseRupiahInput(_amountCtrl.text);

    String? limitWarning;
    if (_type == TxType.expense &&
        typedAmount > 0 &&
        widget.store.settings.limitEnabled &&
        widget.store.settings.monthlyLimit > 0 &&
        monthKeyOf(_date) == widget.store.currentMonthKey) {
      final oldExpense = (_isEditing &&
              widget.editing!.type == TxType.expense &&
              widget.editing!.monthKey == widget.store.currentMonthKey)
          ? widget.editing!.amount
          : 0;
      final projected =
          widget.store.currentMonthRecap.expense - oldExpense + typedAmount;
      if (projected > widget.store.settings.monthlyLimit) {
        final over = projected - widget.store.settings.monthlyLimit;
        limitWarning = 'Melewati batas bulanan (${formatRupiah(over)})';
      }
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.textSecondary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isEditing ? 'Edit Transaksi' : 'Catat Transaksi',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  if (_isEditing)
                    IconButton(
                      tooltip: 'Hapus transaksi',
                      icon: Icon(Icons.delete_outline_rounded, color: p.expense),
                      onPressed: () async {
                        await widget.store.deleteTransaction(widget.editing!.id);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ColorSelectPill(
                      palette: p,
                      label: 'Pengeluaran',
                      selected: _type == TxType.expense,
                      activeColor: p.expense,
                      onTap: () => _switchType(TxType.expense),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ColorSelectPill(
                      palette: p,
                      label: 'Pemasukan',
                      selected: _type == TxType.income,
                      activeColor: p.income,
                      onTap: () => _switchType(TxType.income),
                    ),
                  ),
                ],
              ),
              if (_type == TxType.expense && !_isEditing) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ThemedPillButton(
                        palette: p,
                        secondary: true,
                        icon: Icons.camera_alt_rounded,
                        label: _scanning ? 'Membaca...' : 'Scan Struk',
                        onPressed: _scanning
                            ? null
                            : () => _scanReceipt(ImageSource.camera),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ThemedPillButton(
                        palette: p,
                        secondary: true,
                        icon: Icons.photo_library_rounded,
                        label: 'Galeri',
                        onPressed: _scanning
                            ? null
                            : () => _scanReceipt(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
              ],
              if (_scanFeedback != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _scanFeedback!,
                    style: TextStyle(fontSize: 12, color: p.textPrimary),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [RupiahInputFormatter()],
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                ),
                decoration: InputDecoration(
                  labelText: 'Nominal',
                  prefixText: 'Rp ',
                  hintText: '25.000',
                  suffixIcon: _amountCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _amountCtrl.clear();
                            setState(() => _error = null);
                          },
                        )
                      : null,
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 8),
              RupiahIndicatorBox(
                palette: p,
                amount: typedAmount,
                contextLabel: _type.label,
                highlightColor: _type == TxType.income ? p.income : p.expense,
                warningText: limitWarning,
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final quick in const [10000, 25000, 50000, 100000]) ...[
                      ColorSelectPill(
                        palette: p,
                        label: '+${quick ~/ 1000}rb',
                        selected: false,
                        compact: true,
                        onTap: () => _addQuickAmount(quick),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Kantong',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              _WalletPickerRow(
                palette: p,
                wallets: wallets,
                selected: _wallet,
                onSelect: (w) => setState(() => _wallet = w),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Text(
                    'Kategori',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _addCustomCategoryInline,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.add_rounded, size: 15, color: p.accent),
                          const SizedBox(width: 3),
                          Text(
                            'Tambah',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _CategoryTwoRowPicker(
                palette: p,
                type: _type,
                categories: categories,
                selected: _category,
                onSelect: (cat) => setState(() => _category = cat),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _noteCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  hintText: 'Contoh: Makan siang',
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.calendar_today_rounded,
                      size: 16, color: p.textSecondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      formatShortDate(_date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: p.textSecondary, fontSize: 13),
                    ),
                  ),
                  TextButton(
                    onPressed: _pickDate,
                    child: Text('Ubah tanggal', style: TextStyle(color: p.accent)),
                  ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 4),
                Text(_error!, style: TextStyle(color: p.expense, fontSize: 13)),
              ],
              const SizedBox(height: 10),
              ThemedPillButton(
                palette: p,
                label: _isEditing ? 'Simpan Perubahan' : 'Simpan',
                icon: Icons.check_rounded,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean, spacious bottom sheet for Recurring Templates (replaces cramped dropdown dialog).
Future<void> showRecurringTemplateDialog(
  BuildContext context,
  FinanceStore store,
  AppPalette palette,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(palette.radius)),
    ),
    builder: (ctx) => _RecurringTemplateSheet(store: store, palette: palette),
  );
}

class _RecurringTemplateSheet extends StatefulWidget {
  const _RecurringTemplateSheet({required this.store, required this.palette});

  final FinanceStore store;
  final AppPalette palette;

  @override
  State<_RecurringTemplateSheet> createState() =>
      _RecurringTemplateSheetState();
}

class _RecurringTemplateSheetState extends State<_RecurringTemplateSheet> {
  final _nameCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  TxType _type = TxType.expense;
  late String _wallet;
  late String _category;
  bool _autoSchedule = false;
  int _autoDay = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    _wallet = widget.store.wallets.first;
    _category = widget.store.categoriesFor(_type).first;
    _autoDay = widget.store.now.day.clamp(1, 31);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final amount = parseRupiahInput(_amountCtrl.text);
    if (name.isEmpty) {
      setState(() => _error = 'Isi nama transaksi rutin');
      return;
    }
    if (amount <= 0) {
      setState(() => _error = 'Isi nominal lebih dari Rp 0');
      return;
    }
    final executedNow = await widget.store.addRecurringTemplate(
      name: name,
      type: _type,
      amount: amount,
      category: _category,
      wallet: _wallet,
      autoDay: _autoSchedule ? _autoDay : null,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
    if (_autoSchedule) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              executedNow
                  ? '$name otomatis tercatat hari ini & terjadwal tiap tgl $_autoDay'
                  : '$name dijadwalkan otomatis tiap tanggal $_autoDay',
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    final wallets = widget.store.wallets;
    if (!wallets.contains(_wallet)) _wallet = wallets.first;
    final cats = widget.store.categoriesFor(_type);
    if (!cats.contains(_category)) _category = cats.first;
    final typed = parseRupiahInput(_amountCtrl.text);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          14,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.textSecondary.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Transaksi Rutin Baru',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama',
                  hintText: 'Contoh: Bayar Kos / Uang Saku',
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ColorSelectPill(
                      palette: p,
                      label: 'Pengeluaran',
                      selected: _type == TxType.expense,
                      activeColor: p.expense,
                      onTap: () => setState(() {
                        _type = TxType.expense;
                        _category = widget.store.categoriesFor(_type).first;
                      }),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ColorSelectPill(
                      palette: p,
                      label: 'Pemasukan',
                      selected: _type == TxType.income,
                      activeColor: p.income,
                      onTap: () => setState(() {
                        _type = TxType.income;
                        _category = widget.store.categoriesFor(_type).first;
                      }),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [RupiahInputFormatter()],
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
                decoration: const InputDecoration(
                  labelText: 'Nominal',
                  prefixText: 'Rp ',
                  hintText: '500.000',
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 8),
              RupiahIndicatorBox(
                palette: p,
                amount: typed,
                contextLabel: _type.label,
                highlightColor: _type == TxType.income ? p.income : p.expense,
              ),
              const SizedBox(height: 14),
              Text(
                'Kantong',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              _WalletPickerRow(
                palette: p,
                wallets: wallets,
                selected: _wallet,
                onSelect: (w) => setState(() => _wallet = w),
              ),
              const SizedBox(height: 14),
              Text(
                'Kategori',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              _CategoryTwoRowPicker(
                palette: p,
                type: _type,
                categories: cats,
                selected: _category,
                onSelect: (c) => setState(() => _category = c),
              ),
              const SizedBox(height: 14),
              Text(
                'Jadwal',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: ColorSelectPill(
                      palette: p,
                      label: 'Manual (1-tap)',
                      selected: !_autoSchedule,
                      compact: true,
                      onTap: () => setState(() => _autoSchedule = false),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ColorSelectPill(
                      palette: p,
                      label: 'Otomatis',
                      selected: _autoSchedule,
                      compact: true,
                      onTap: () => setState(() => _autoSchedule = true),
                    ),
                  ),
                ],
              ),
              if (_autoSchedule) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: p.background.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.border.withValues(alpha: 0.7)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.event_repeat_rounded,
                              size: 16, color: p.accent),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Otomatis tiap tanggal $_autoDay',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Clean 7-column mini calendar grid so user can tap any day 1..31 directly
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: 31,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 5,
                          crossAxisSpacing: 5,
                          mainAxisExtent: 34,
                        ),
                        itemBuilder: (_, idx) {
                          final day = idx + 1;
                          final active = _autoDay == day;
                          final fg = active
                              ? p.onAccent
                              : p.textPrimary;
                          return Material(
                            color: active ? p.accent : p.surfaceAlt,
                            borderRadius: BorderRadius.circular(9),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(9),
                              onTap: () => setState(() => _autoDay = day),
                              child: Center(
                                child: Text(
                                  '$day',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: active
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: fg,
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tgl 29–31 otomatis jalan di hari terakhir bulan yang lebih pendek.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: p.expense, fontSize: 13)),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ThemedPillButton(
                      palette: p,
                      secondary: true,
                      label: 'Batal',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ThemedPillButton(
                      palette: p,
                      icon: Icons.check_rounded,
                      label: 'Simpan',
                      onPressed: _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showManageWalletsDialog(
  BuildContext context,
  FinanceStore store,
  AppPalette palette,
) {
  final addCtrl = TextEditingController();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(palette.radius)),
    ),
    builder: (ctx) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            14,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: palette.textSecondary.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Atur Kantong',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                for (final w in store.wallets)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading:
                        Icon(iconForWallet(w), size: 20, color: palette.accent),
                    title: Text(
                      w,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined, size: 19),
                          tooltip: 'Ganti nama',
                          onPressed: () async {
                            final renameCtrl = TextEditingController(text: w);
                            final next = await showDialog<String>(
                              context: ctx,
                              builder: (dCtx) => AlertDialog(
                                backgroundColor: palette.surface,
                                title: const Text('Ganti Nama Kantong'),
                                content: TextField(
                                  controller: renameCtrl,
                                  autofocus: true,
                                  textCapitalization: TextCapitalization.none,
                                  decoration: const InputDecoration(
                                    labelText: 'Nama baru',
                                    hintText: 'Bebas huruf besar atau kecil',
                                  ),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.of(dCtx).pop(),
                                    child: const Text('Batal'),
                                  ),
                                  FilledButton(
                                    onPressed: () => Navigator.of(dCtx)
                                        .pop(renameCtrl.text.trim()),
                                    child: const Text('Simpan'),
                                  ),
                                ],
                              ),
                            );
                            if (next != null && next.isNotEmpty) {
                              await store.renameWallet(w, next);
                            }
                          },
                        ),
                        if (store.wallets.length > 1)
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded,
                                size: 19),
                            tooltip: 'Hapus',
                            onPressed: () => store.removeWallet(w),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: addCtrl,
                        textCapitalization: TextCapitalization.none,
                        decoration: const InputDecoration(
                          labelText: 'Kantong baru',
                          hintText: 'Contoh: Gaji / Uang Saku',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ThemedPillButton(
                      palette: palette,
                      label: 'Tambah',
                      onPressed: () async {
                        final name = addCtrl.text.trim();
                        if (name.isEmpty) return;
                        await store.addWallet(name);
                        addCtrl.clear();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ThemedPillButton(
                  palette: palette,
                  secondary: true,
                  label: 'Selesai',
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> showSpendingLimitDialog(
  BuildContext context,
  FinanceStore store,
  AppPalette palette,
) {
  final ctrl = TextEditingController(
    text: store.settings.monthlyLimit > 0
        ? formatRupiahDigits(store.settings.monthlyLimit)
        : '',
  );
  var enabled = store.settings.limitEnabled;

  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final typed = parseRupiahInput(ctrl.text);
        return AlertDialog(
          backgroundColor: palette.surface,
          title: const Text('Batas Bulanan'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Aktifkan'),
                  value: enabled,
                  onChanged: (v) => setLocal(() => enabled = v),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  enabled: enabled,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Batas per bulan',
                    prefixText: 'Rp ',
                    hintText: '0',
                  ),
                  onChanged: (_) => setLocal(() {}),
                ),
                if (enabled) ...[
                  const SizedBox(height: 8),
                  RupiahIndicatorBox(
                    palette: palette,
                    amount: typed,
                    contextLabel: 'Batas',
                    highlightColor: palette.accent,
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final value = parseRupiahInput(ctrl.text);
                await store.setSpendingLimit(
                  enabled: enabled,
                  monthlyLimit: value,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showGoalFormDialog(
  BuildContext context,
  FinanceStore store,
  AppPalette palette, {
  SavingGoal? editing,
}) {
  final nameCtrl = TextEditingController(text: editing?.name ?? '');
  final targetCtrl = TextEditingController(
    text: editing != null ? formatRupiahDigits(editing.targetAmount) : '',
  );
  final initialCtrl = TextEditingController(
    text: editing != null ? formatRupiahDigits(editing.savedAmount) : '',
  );
  final noteCtrl = TextEditingController(text: editing?.note ?? '');
  var sourceWallet = store.wallets.first;
  String? error;

  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final targetVal = parseRupiahInput(targetCtrl.text);
        final initVal = parseRupiahInput(initialCtrl.text);
        return AlertDialog(
          backgroundColor: palette.surface,
          title: Text(editing == null ? 'Target Baru' : 'Edit Target'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama target',
                    hintText: 'Contoh: Beli Laptop',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: targetCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Nominal target',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) => setLocal(() => error = null),
                ),
                const SizedBox(height: 8),
                RupiahIndicatorBox(
                  palette: palette,
                  amount: targetVal,
                  contextLabel: 'Target',
                  highlightColor: palette.accent,
                ),
                if (editing == null) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: initialCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [RupiahInputFormatter()],
                    decoration: const InputDecoration(
                      labelText: 'Tabungan awal (opsional)',
                      prefixText: 'Rp ',
                    ),
                    onChanged: (_) => setLocal(() {}),
                  ),
                  if (initVal > 0) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Diambil dari kantong:',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _WalletPickerRow(
                      palette: palette,
                      wallets: store.wallets,
                      selected: sourceWallet,
                      onSelect: (w) => setLocal(() => sourceWallet = w),
                    ),
                  ],
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!,
                      style: TextStyle(color: palette.expense, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                final target = parseRupiahInput(targetCtrl.text);
                if (name.isEmpty) {
                  setLocal(() => error = 'Nama target wajib diisi');
                  return;
                }
                if (target <= 0) {
                  setLocal(() => error = 'Nominal target harus lebih dari 0');
                  return;
                }
                if (editing == null) {
                  await store.addGoal(
                    name: name,
                    targetAmount: target,
                    initialSaved: parseRupiahInput(initialCtrl.text),
                    sourceWallet: initVal > 0 ? sourceWallet : null,
                    note: noteCtrl.text,
                  );
                } else {
                  await store.updateGoal(
                    id: editing.id,
                    name: name,
                    targetAmount: target,
                    note: noteCtrl.text,
                  );
                }
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showAdjustGoalDialog(
  BuildContext context,
  FinanceStore store,
  AppPalette palette,
  SavingGoal goal, {
  required bool isDeposit,
}) {
  final ctrl = TextEditingController();
  var chosenWallet = store.wallets.first;
  String? error;

  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final typed = parseRupiahInput(ctrl.text);
        return AlertDialog(
          backgroundColor: palette.surface,
          title:
              Text(isDeposit ? 'Setor · ${goal.name}' : 'Tarik · ${goal.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Terkumpul: ${formatRupiah(goal.savedAmount)}',
                  style: TextStyle(fontSize: 13, color: palette.textSecondary),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nominal',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) => setLocal(() => error = null),
                ),
                const SizedBox(height: 8),
                RupiahIndicatorBox(
                  palette: palette,
                  amount: typed,
                  contextLabel: isDeposit ? 'Setor' : 'Tarik',
                  highlightColor: isDeposit ? palette.income : palette.expense,
                ),
                const SizedBox(height: 12),
                Text(
                  isDeposit ? 'Diambil dari kantong' : 'Masuk ke kantong',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                _WalletPickerRow(
                  palette: palette,
                  wallets: store.wallets,
                  selected: chosenWallet,
                  onSelect: (w) => setLocal(() => chosenWallet = w),
                ),
                const SizedBox(height: 6),
                Text(
                  'Saldo $chosenWallet: ${formatRupiah(store.walletBalance(chosenWallet))}',
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!,
                      style: TextStyle(color: palette.expense, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final value = parseRupiahInput(ctrl.text);
                if (value <= 0) {
                  setLocal(() => error = 'Nominal harus lebih dari 0');
                  return;
                }
                if (!isDeposit && value > goal.savedAmount) {
                  setLocal(() => error = 'Melebihi saldo target');
                  return;
                }
                await store.adjustGoalAmount(
                  goal.id,
                  isDeposit ? value : -value,
                  wallet: chosenWallet,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: Text(isDeposit ? 'Setor' : 'Tarik'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showDebtFormDialog(
  BuildContext context,
  FinanceStore store,
  AppPalette palette,
) {
  final personCtrl = TextEditingController();
  final amountCtrl = TextEditingController();
  final noteCtrl = TextEditingController();
  var type = DebtType.payable;
  var chosenWallet = store.wallets.first;
  var syncWallet = true;
  DateTime? dueDate;
  String? error;

  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final typed = parseRupiahInput(amountCtrl.text);
        final isPayable = type == DebtType.payable;
        return AlertDialog(
          backgroundColor: palette.surface,
          title: const Text('Catat Utang / Piutang'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ColorSelectPill(
                        palette: palette,
                        label: 'Utang',
                        selected: isPayable,
                        activeColor: palette.expense,
                        compact: true,
                        onTap: () => setLocal(() => type = DebtType.payable),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ColorSelectPill(
                        palette: palette,
                        label: 'Piutang',
                        selected: !isPayable,
                        activeColor: palette.income,
                        compact: true,
                        onTap: () => setLocal(() => type = DebtType.receivable),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isPayable
                      ? 'Utang: uang yang kamu pinjam dari orang lain.'
                      : 'Piutang: uangmu yang dipinjam orang lain.',
                  style: TextStyle(fontSize: 11.5, color: palette.textSecondary),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: personCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: isPayable ? 'Pinjam dari siapa?' : 'Siapa yang pinjam?',
                    hintText: 'Contoh: Budi',
                  ),
                  onChanged: (_) => setLocal(() => error = null),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Nominal',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) => setLocal(() => error = null),
                ),
                const SizedBox(height: 8),
                RupiahIndicatorBox(
                  palette: palette,
                  amount: typed,
                  contextLabel: type.label,
                  highlightColor: isPayable ? palette.expense : palette.income,
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Sinkron ke saldo Kantong',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    isPayable
                        ? 'Otomatis tambah saldo Kantong terpilih'
                        : 'Otomatis kurangi saldo Kantong terpilih',
                    style: const TextStyle(fontSize: 11),
                  ),
                  value: syncWallet,
                  onChanged: (v) => setLocal(() => syncWallet = v),
                ),
                if (syncWallet) ...[
                  const SizedBox(height: 4),
                  _WalletPickerRow(
                    palette: palette,
                    wallets: store.wallets,
                    selected: chosenWallet,
                    onSelect: (w) => setLocal(() => chosenWallet = w),
                  ),
                ],
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: ctx,
                      initialDate: dueDate ?? store.now.add(const Duration(days: 7)),
                      firstDate: store.now.subtract(const Duration(days: 365)),
                      lastDate: store.now.add(const Duration(days: 3650)),
                    );
                    if (picked != null) {
                      setLocal(() => dueDate = picked);
                    }
                  },
                  icon: const Icon(Icons.event_outlined, size: 17),
                  label: Text(
                    dueDate == null
                        ? 'Jatuh tempo (opsional)'
                        : 'Jatuh tempo: ${formatShortDate(dueDate!)}',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    hintText: 'Contoh: Talangin makan siang',
                  ),
                ),
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: TextStyle(color: palette.expense, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final person = personCtrl.text.trim();
                final value = parseRupiahInput(amountCtrl.text);
                if (person.isEmpty) {
                  setLocal(() => error = 'Nama orang wajib diisi');
                  return;
                }
                if (value <= 0) {
                  setLocal(() => error = 'Nominal harus lebih dari 0');
                  return;
                }
                await store.addDebt(
                  type: type,
                  person: person,
                  amount: value,
                  wallet: chosenWallet,
                  note: noteCtrl.text,
                  dueDate: dueDate,
                  syncWallet: syncWallet,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    ),
  );
}

Future<void> showPayDebtDialog(
  BuildContext context,
  FinanceStore store,
  AppPalette palette,
  DebtItem debt,
) {
  final ctrl = TextEditingController(text: formatRupiahDigits(debt.remaining));
  var chosenWallet =
      store.wallets.contains(debt.wallet) ? debt.wallet : store.wallets.first;
  var syncWallet = true;
  String? error;
  final isPayable = debt.type == DebtType.payable;

  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) {
        final typed = parseRupiahInput(ctrl.text);
        return AlertDialog(
          backgroundColor: palette.surface,
          title: Text(isPayable ? 'Bayar Utang · ${debt.person}' : 'Terima Piutang · ${debt.person}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Sisa: ${formatRupiah(debt.remaining)}',
                  style: TextStyle(fontSize: 13, color: palette.textSecondary),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ctrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [RupiahInputFormatter()],
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nominal bayar / cicil',
                    prefixText: 'Rp ',
                  ),
                  onChanged: (_) => setLocal(() => error = null),
                ),
                const SizedBox(height: 8),
                RupiahIndicatorBox(
                  palette: palette,
                  amount: typed,
                  contextLabel: isPayable ? 'Bayar' : 'Terima',
                  highlightColor: isPayable ? palette.expense : palette.income,
                ),
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: const Text(
                    'Sinkron ke saldo Kantong',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  value: syncWallet,
                  onChanged: (v) => setLocal(() => syncWallet = v),
                ),
                if (syncWallet) ...[
                  const SizedBox(height: 4),
                  _WalletPickerRow(
                    palette: palette,
                    wallets: store.wallets,
                    selected: chosenWallet,
                    onSelect: (w) => setLocal(() => chosenWallet = w),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 8),
                  Text(error!, style: TextStyle(color: palette.expense, fontSize: 12)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                final value = parseRupiahInput(ctrl.text);
                if (value <= 0) {
                  setLocal(() => error = 'Nominal harus lebih dari 0');
                  return;
                }
                if (value > debt.remaining) {
                  setLocal(() => error = 'Melebihi sisa ${formatRupiah(debt.remaining)}');
                  return;
                }
                await store.payDebt(
                  debt.id,
                  value,
                  wallet: chosenWallet,
                  syncWallet: syncWallet,
                );
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: Text(typed >= debt.remaining ? 'Lunasi' : 'Simpan Cicilan'),
            ),
          ],
        );
      },
    ),
  );
}
