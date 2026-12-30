import 'package:flutter/material.dart';

import 'models.dart';
import 'reminder_service.dart';
import 'report_exporter.dart';
import 'store.dart';
import 'theme_kit.dart';
import 'tx_sheet.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.store});

  final FinanceStore store;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late TextEditingController _limitCtrl;
  final _catCtrl = TextEditingController();
  TxType _customCatType = TxType.expense;
  String? _exportMonth;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    final initialLimit = widget.store.settings.monthlyLimit;
    _limitCtrl = TextEditingController(
      text: initialLimit > 0 ? formatRupiahDigits(initialLimit) : '',
    );
    _exportMonth = widget.store.currentMonthKey;
  }

  @override
  void dispose() {
    _limitCtrl.dispose();
    _catCtrl.dispose();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _saveLimitAmount() async {
    final value = parseRupiahInput(_limitCtrl.text);
    await widget.store.setSpendingLimit(monthlyLimit: value);
    if (!mounted) return;
    FocusScope.of(context).unfocus();
    _snack('Batas disimpan: ${formatRupiah(value)}');
  }

  Future<void> _toggleReminder(bool enabled) async {
    final s = widget.store.settings;
    final ok = await ReminderService.syncDailyReminder(
      enabled: enabled,
      hour: s.reminderHour,
      minute: s.reminderMinute,
    );
    if (!ok && enabled) {
      _snack('Aktifkan izin notifikasi di pengaturan HP.');
      return;
    }
    await widget.store.setReminder(enabled: enabled);
    if (enabled) {
      _snack(
        'Pengingat aktif jam ${formatTimeLabel(s.reminderHour, s.reminderMinute)}',
      );
    }
  }

  Future<void> _pickReminderTime() async {
    final s = widget.store.settings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute),
    );
    if (picked == null) return;
    await widget.store.setReminder(hour: picked.hour, minute: picked.minute);
    if (widget.store.settings.reminderEnabled) {
      await ReminderService.syncDailyReminder(
        enabled: true,
        hour: picked.hour,
        minute: picked.minute,
      );
    }
    _snack('Jam pengingat: ${formatTimeLabel(picked.hour, picked.minute)}');
  }

  Future<void> _toggleAutoArchive(bool enabled) async {
    final archived = await widget.store.setAutoArchiveMonthly(enabled);
    if (enabled && archived > 0) {
      _snack('$archived transaksi lama diringkas ke Rekap.');
    }
  }

  Future<void> _addCustomCategory() async {
    final name = _catCtrl.text.trim();
    if (name.isEmpty) return;
    await widget.store.addCustomCategory(_customCatType, name);
    _catCtrl.clear();
    if (mounted) FocusScope.of(context).unfocus();
  }

  Future<void> _export({required bool isPdf}) async {
    setState(() => _exporting = true);
    try {
      final file = await exportAndShareReport(
        widget.store,
        isPdf: isPdf,
        monthKey: _exportMonth,
      );
      _snack(
        '${isPdf ? "PDF" : "Excel"} dibuat (${file.path.split(RegExp(r"[\\/]")).last})',
      );
    } catch (e) {
      _snack('Gagal ekspor: $e');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final s = widget.store.settings;
        final palette = AppPalette.of(s.themeMode);
        final currentInputLimit = parseRupiahInput(_limitCtrl.text);
        final months = widget.store.availableMonths;
        if (_exportMonth != null && !months.contains(_exportMonth)) {
          _exportMonth = months.first;
        }
        final customCats = _customCatType == TxType.income
            ? s.customIncomeCategories
            : s.customExpenseCategories;

        return ThemedBackground(
          palette: palette,
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              title: Text(
                'Pengaturan',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: palette.textPrimary,
                ),
              ),
              iconTheme: IconThemeData(color: palette.textPrimary),
            ),
            body: ListView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 36),
              children: [
                _SettingsHeading(palette: palette, title: 'Tema Tampilan'),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: AppThemeMode.values.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    mainAxisExtent: 132,
                  ),
                  itemBuilder: (_, i) {
                    final mode = AppThemeMode.values[i];
                    return _ThemeOptionCard(
                      mode: mode,
                      palette: palette,
                      selected: s.themeMode == mode,
                      onTap: () => widget.store.setThemeMode(mode),
                    );
                  },
                ),
                const SizedBox(height: 20),
                _SettingsHeading(palette: palette, title: 'Ukuran Font'),
                const SizedBox(height: 10),
                ThemedCard(
                  palette: palette,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      for (var i = 0;
                          i < FontScaleOption.values.length;
                          i++) ...[
                        Expanded(
                          child: ColorSelectPill(
                            palette: palette,
                            label: FontScaleOption.values[i].label,
                            selected: s.fontScale == FontScaleOption.values[i],
                            onTap: () => widget.store
                                .setFontScale(FontScaleOption.values[i]),
                          ),
                        ),
                        if (i < FontScaleOption.values.length - 1)
                          const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _SettingsHeading(palette: palette, title: 'Kantong & Kategori'),
                const SizedBox(height: 10),
                ThemedCard(
                  palette: palette,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final w in widget.store.wallets)
                            ColorSelectPill(
                              palette: palette,
                              icon: iconForWallet(w),
                              label: w,
                              selected: false,
                              compact: true,
                              onTap: () => showManageWalletsDialog(
                                context,
                                widget.store,
                                palette,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ThemedPillButton(
                        palette: palette,
                        secondary: true,
                        icon: Icons.edit_outlined,
                        label: 'Ubah / Tambah Kantong',
                        onPressed: () => showManageWalletsDialog(
                          context,
                          widget.store,
                          palette,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        child: Divider(
                          height: 1,
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                      ),
                      Text(
                        'Kategori Custom',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: palette.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ColorSelectPill(
                              palette: palette,
                              label: 'Pengeluaran',
                              selected: _customCatType == TxType.expense,
                              activeColor: palette.expense,
                              compact: true,
                              onTap: () => setState(
                                () => _customCatType = TxType.expense,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ColorSelectPill(
                              palette: palette,
                              label: 'Pemasukan',
                              selected: _customCatType == TxType.income,
                              activeColor: palette.income,
                              compact: true,
                              onTap: () => setState(
                                () => _customCatType = TxType.income,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _catCtrl,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Nama kategori baru',
                                hintText: 'Contoh: Skripsi',
                              ),
                              onSubmitted: (_) => _addCustomCategory(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ThemedPillButton(
                            palette: palette,
                            label: 'Tambah',
                            onPressed: _addCustomCategory,
                          ),
                        ],
                      ),
                      if (customCats.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final cat in customCats)
                              InputChip(
                                label: Text(cat),
                                onDeleted: () => widget.store
                                    .removeCustomCategory(_customCatType, cat),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _SettingsHeading(palette: palette, title: 'Batas & Rutin'),
                const SizedBox(height: 10),
                ThemedCard(
                  palette: palette,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Batas Pengeluaran Bulanan',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: s.limitEnabled,
                            onChanged: (v) =>
                                widget.store.setSpendingLimit(enabled: v),
                          ),
                        ],
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: s.limitEnabled
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SizedBox(height: 10),
                                  TextField(
                                    controller: _limitCtrl,
                                    keyboardType: TextInputType.number,
                                    inputFormatters: [RupiahInputFormatter()],
                                    decoration: const InputDecoration(
                                      labelText: 'Nominal batas',
                                      prefixText: 'Rp ',
                                      hintText: '0',
                                    ),
                                    onChanged: (_) => setState(() {}),
                                  ),
                                  const SizedBox(height: 8),
                                  RupiahIndicatorBox(
                                    palette: palette,
                                    amount: currentInputLimit,
                                    contextLabel: 'Batas',
                                    highlightColor: palette.accent,
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      for (final preset in const [
                                        500000,
                                        1000000,
                                        1500000,
                                        2000000,
                                      ])
                                        ColorSelectPill(
                                          palette: palette,
                                          label: formatRupiahShort(preset),
                                          selected: currentInputLimit == preset,
                                          compact: true,
                                          onTap: () {
                                            _limitCtrl.text =
                                                formatRupiahDigits(preset);
                                            setState(() {});
                                          },
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  ThemedPillButton(
                                    palette: palette,
                                    label: 'Simpan Batas',
                                    icon: Icons.check_rounded,
                                    onPressed: _saveLimitAmount,
                                  ),
                                ],
                              )
                            : const SizedBox.shrink(),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(
                          height: 1,
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tampilkan Strip Rutin di Beranda',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Muncul otomatis saat ada template rutin',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: s.recurringEnabled,
                            onChanged: widget.store.setRecurringEnabled,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _SettingsHeading(palette: palette, title: 'Otomatis'),
                const SizedBox(height: 10),
                ThemedCard(
                  palette: palette,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Pengingat Harian',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Tiap jam ${formatTimeLabel(s.reminderHour, s.reminderMinute)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _pickReminderTime,
                            child: Text(
                              'Ubah',
                              style: TextStyle(
                                color: palette.accent,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Switch.adaptive(
                            value: s.reminderEnabled,
                            onChanged: _toggleReminder,
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Divider(
                          height: 1,
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Hapus Riwayat Tiap Bulan',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                Text(
                                  'Riwayat lama diringkas otomatis ke Rekap',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: s.autoArchiveMonthly,
                            onChanged: _toggleAutoArchive,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _SettingsHeading(palette: palette, title: 'Ekspor Laporan'),
                const SizedBox(height: 10),
                ThemedCard(
                  palette: palette,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ColorSelectPill(
                              palette: palette,
                              label: 'Semua Periode',
                              selected: _exportMonth == null,
                              compact: true,
                              onTap: () => setState(() => _exportMonth = null),
                            ),
                            for (final m in months) ...[
                              const SizedBox(width: 8),
                              ColorSelectPill(
                                palette: palette,
                                label: formatMonthLabel(m),
                                selected: _exportMonth == m,
                                compact: true,
                                onTap: () => setState(() => _exportMonth = m),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: ThemedPillButton(
                              palette: palette,
                              icon: Icons.table_chart_rounded,
                              label: _exporting ? 'Proses...' : 'Excel',
                              onPressed: _exporting
                                  ? null
                                  : () => _export(isPdf: false),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ThemedPillButton(
                              palette: palette,
                              secondary: true,
                              icon: Icons.picture_as_pdf_rounded,
                              label: _exporting ? 'Proses...' : 'PDF',
                              onPressed:
                                  _exporting ? null : () => _export(isPdf: true),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _SettingsHeading(palette: palette, title: 'Data & Tentang'),
                const SizedBox(height: 10),
                ThemedCard(
                  palette: palette,
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Reset Semua Data Keuangan',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Hapus transaksi, target & utang. Tema dan nama kantong tetap tersimpan.',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: palette.expense,
                              side: BorderSide(color: palette.expense),
                            ),
                            onPressed: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (dCtx) => AlertDialog(
                                  backgroundColor: palette.surface,
                                  title: const Text('Reset Semua Data?'),
                                  content: const Text(
                                    'Semua transaksi, arsip bulanan, target tabungan, dan catatan utang/piutang akan dihapus permanen. Lanjutkan?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () =>
                                          Navigator.of(dCtx).pop(false),
                                      child: const Text('Batal'),
                                    ),
                                    FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: palette.expense,
                                      ),
                                      onPressed: () =>
                                          Navigator.of(dCtx).pop(true),
                                      child: const Text('Hapus Semua'),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await widget.store.resetAllData();
                                _limitCtrl.clear();
                                _snack('Semua data keuangan berhasil direset.');
                              }
                            },
                            child: const Text('Reset'),
                          ),
                        ],
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Divider(
                          height: 1,
                          color: palette.border.withValues(alpha: 0.6),
                        ),
                      ),
                      Row(
                        children: [
                          Image.asset(
                            'assets/logo_header.png',
                            width: 34,
                            height: 34,
                            fit: BoxFit.contain,
                            color: palette.isVoltLime
                                ? const Color(0xFFC6F135)
                                : palette.isCute
                                    ? const Color(0xFFE84382)
                                    : palette.textPrimary,
                            colorBlendMode: BlendMode.srcIn,
                            errorBuilder: (_, _, _) => Icon(
                              Icons.savings_rounded,
                              size: 26,
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'LokaSaku v2.0.1',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: palette.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Dibuat oleh uno-void · 100% Offline',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading({required this.palette, required this.title});

  final AppPalette palette;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w800,
        color: palette.textPrimary,
      ),
    );
  }
}

class _ThemeOptionCard extends StatelessWidget {
  const _ThemeOptionCard({
    required this.mode,
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final AppThemeMode mode;
  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  String _subtitleFor(AppThemeMode m) {
    switch (m) {
      case AppThemeMode.sageMint:
        return 'Kartu hitam mint';
      case AppThemeMode.lightClean:
        return 'Bersih & tenang';
      case AppThemeMode.voltLime:
        return 'Dark neon lime';
      case AppThemeMode.cute:
        return 'Pastel lembut';
    }
  }

  List<Color> _swatchesFor(AppPalette p) {
    if (p.isSageMint) {
      return const [Color(0xFF0E1510), Color(0xFF8AE868), Color(0xFFDDE6DD)];
    }
    if (p.isVoltLime) {
      return const [Color(0xFFC6F135), Color(0xFF141E0C), Color(0xFFE4FD88)];
    }
    if (p.isCute) {
      return const [Color(0xFFE84382), Color(0xFFFF85B3), Color(0xFFFFE6F0)];
    }
    return const [Color(0xFF0F172A), Color(0xFF10B981), Color(0xFFEEF2F6)];
  }

  @override
  Widget build(BuildContext context) {
    final preview = AppPalette.of(mode);
    final outerRadius = BorderRadius.circular(18);
    final bannerRadius = BorderRadius.circular(12);
    final swatches = _swatchesFor(preview);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: outerRadius,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: outerRadius,
            color: palette.surface,
            border: Border.all(
              color: selected
                  ? palette.accent
                  : palette.border.withValues(alpha: 0.8),
              width: selected ? 2.2 : 1.1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: palette.accent.withValues(alpha: 0.14),
                      offset: const Offset(0, 4),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 56,
                width: double.infinity,
                child: Stack(
                  children: [
                    Container(
                      width: double.infinity,
                      height: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: bannerRadius,
                        color: preview.isVoltLime ? null : preview.background,
                        gradient: preview.isVoltLime
                            ? const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [Color(0xFFC6F135), Color(0xFF0A1105)],
                              )
                            : preview.isCute
                                ? const LinearGradient(
                                    colors: [
                                      Color(0xFFFFD6E8),
                                      Color(0xFFFFEEF6),
                                    ],
                                  )
                                : null,
                        border: Border.all(
                          color: preview.border.withValues(alpha: 0.65),
                          width: 1,
                        ),
                      ),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: preview.isSageMint
                                ? const Color(0xFF0E1510)
                                : preview.surface,
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: preview.border.withValues(alpha: 0.65),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var i = 0; i < swatches.length; i++) ...[
                                Container(
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: swatches[i],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                if (i < swatches.length - 1)
                                  const SizedBox(width: 6),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (selected)
                      Positioned(
                        top: 5,
                        right: 5,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: BoxDecoration(
                            color: palette.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: palette.surface, width: 1.5),
                          ),
                          child: Icon(
                            Icons.check_rounded,
                            size: 13,
                            color: palette.onAccent,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              Text(
                mode.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: selected ? palette.accent : palette.textPrimary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                _subtitleFor(mode),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
