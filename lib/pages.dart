import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'charts.dart';
import 'models.dart';
import 'report_exporter.dart';
import 'store.dart';
import 'theme_kit.dart';
import 'tx_sheet.dart';

// ─────────────────────────────────────────────────────────────────────────────
// BERANDA (HOME PAGE) — Calm, airy fintech dashboard
// ─────────────────────────────────────────────────────────────────────────────

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.store,
    required this.palette,
    required this.onJumpTab,
    required this.onOpenSettings,
  });

  final FinanceStore store;
  final AppPalette palette;
  final ValueChanged<int> onJumpTab;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final recap = store.currentMonthRecap;
    final recent =
        store.transactionsFor(monthKey: store.currentMonthKey).take(4).toList();
    final hidden = store.settings.hideBalance;
    final showLimitStrip =
        store.settings.limitEnabled && store.settings.monthlyLimit > 0;
    final showRecurringStrip =
        store.settings.recurringEnabled && store.recurringTemplates.isNotEmpty;

    final bodyChildren = <Widget>[
      if (store.autoRecurringNotices.isNotEmpty) ...[
        _AutoRecurringNoticeCard(
          notices: store.autoRecurringNotices,
          palette: palette,
          onDismiss: store.dismissAutoRecurringNotices,
        ),
        const SizedBox(height: 16),
      ],
      if (!palette.isVoltLime) ...[
        _FintechHeroCard(
          store: store,
          palette: palette,
          recap: recap,
          hidden: hidden,
        ),
        const SizedBox(height: 18),
      ],
      // 4 calm circular fintech quick actions: Keluar, Masuk, Scan, Rutin
      _QuickActionRow(
        store: store,
        palette: palette,
      ),
      if (showLimitStrip) ...[
        const SizedBox(height: 14),
        _CompactLimitStrip(
          store: store,
          palette: palette,
          hidden: hidden,
        ),
      ],
      if (showRecurringStrip) ...[
        const SizedBox(height: 14),
        _RecurringQuickStrip(store: store, palette: palette),
      ],
      if (store.activeDebts.isNotEmpty) ...[
        const SizedBox(height: 14),
        _CompactDebtStrip(
          store: store,
          palette: palette,
          hidden: hidden,
          onTap: () => onJumpTab(1),
        ),
      ],
      const SizedBox(height: 22),
      _WalletSection(store: store, palette: palette, hidden: hidden),
      const SizedBox(height: 22),
      _SectionHeader(
        palette: palette,
        title: 'Transaksi Terbaru',
        actionLabel: 'Semua',
        onAction: () => onJumpTab(3),
      ),
      const SizedBox(height: 10),
      if (recent.isEmpty)
        ThemedCard(
          palette: palette,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          onTap: () => showAddTransactionSheet(context, store, palette),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.add_rounded,
                  size: 21,
                  color: palette.accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Belum ada transaksi bulan ini',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Tap untuk mulai mencatat pemasukan atau pengeluaran.',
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
        )
      else
        ThemedCard(
          palette: palette,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Column(
            children: [
              for (var i = 0; i < recent.length; i++) ...[
                _TxRow(
                  tx: recent[i],
                  palette: palette,
                  hidden: hidden,
                  onTap: () => showAddTransactionSheet(
                    context,
                    store,
                    palette,
                    editing: recent[i],
                  ),
                  onDelete: () => _deleteWithUndo(context, store, recent[i]),
                ),
                if (i < recent.length - 1)
                  Divider(
                    height: 1,
                    color: palette.border.withValues(alpha: 0.45),
                  ),
              ],
            ],
          ),
        ),
    ];

    if (palette.isVoltLime) {
      return ListView(
        padding: const EdgeInsets.only(bottom: 112),
        children: [
          _VoltLimeTopDome(
            store: store,
            palette: palette,
            recap: recap,
            hidden: hidden,
            onOpenSettings: onOpenSettings,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: bodyChildren,
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 112),
      children: [
        _CleanHeader(
          store: store,
          palette: palette,
          onOpenSettings: onOpenSettings,
        ),
        const SizedBox(height: 16),
        ...bodyChildren,
      ],
    );
  }
}

class _CleanHeader extends StatelessWidget {
  const _CleanHeader({
    required this.store,
    required this.palette,
    required this.onOpenSettings,
  });

  final FinanceStore store;
  final AppPalette palette;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final monthLabel = formatMonthLabel(store.currentMonthKey);
    final logoColor =
        palette.isCute ? const Color(0xFFE84382) : palette.textPrimary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 42,
          height: 42,
          child: Image.asset(
            'assets/logo_header.png',
            width: 42,
            height: 42,
            fit: BoxFit.contain,
            color: logoColor,
            colorBlendMode: BlendMode.srcIn,
            errorBuilder: (_, _, _) => Icon(
              Icons.savings_rounded,
              size: 30,
              color: palette.accent,
            ),
          ),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Catatan Keuangan',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 19,
                  height: 1.15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                monthLabel,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: palette.surface,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onOpenSettings,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.7),
                ),
              ),
              child: Icon(
                Icons.settings_rounded,
                size: 20,
                color: palette.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Unified signature fintech hero card for Sage Mint, Light Clean, and Cute.
class _FintechHeroCard extends StatelessWidget {
  const _FintechHeroCard({
    required this.store,
    required this.palette,
    required this.recap,
    required this.hidden,
  });

  final FinanceStore store;
  final AppPalette palette;
  final MonthlyRecap recap;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final spendable = store.totalSpendableBalance;
    final savedGoals = store.totalSavedInGoals;
    final totalWealth = store.totalWealth;

    final bool isSage = palette.isSageMint;
    final bool isCute = palette.isCute;

    final Gradient cardGradient = isSage
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF101712), Color(0xFF0A0F0B)],
          )
        : isCute
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFE84382), Color(0xFFF472B6)],
              )
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
              );

    final Color pillBg = isSage
        ? const Color(0xFF8AE868)
        : isCute
            ? Colors.white.withValues(alpha: 0.24)
            : const Color(0xFF10B981).withValues(alpha: 0.22);

    final Color pillFg = isSage
        ? const Color(0xFF0B130C)
        : isCute
            ? Colors.white
            : const Color(0xFF6EE7B7);

    final Color mutedText = isCute
        ? Colors.white.withValues(alpha: 0.82)
        : const Color(0xFF94A3B8);

    final Color incomeText = isSage
        ? const Color(0xFF8AE868)
        : isCute
            ? const Color(0xFFD1FAE5)
            : const Color(0xFF34D399);

    final Color expenseText = isCute
        ? const Color(0xFFFFE4E6)
        : const Color(0xFFFB7185);

    return Container(
      decoration: BoxDecoration(
        gradient: cardGradient,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: (isCute
                    ? const Color(0xFFE84382)
                    : const Color(0xFF0D120E))
                .withValues(alpha: 0.22),
            offset: const Offset(0, 10),
            blurRadius: 22,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Tabungan ${formatDisplayMoney(savedGoals, hidden: hidden)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: pillFg,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () => store.setHideBalance(!hidden),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      hidden
                          ? Icons.visibility_off_rounded
                          : Icons.visibility_rounded,
                      size: 20,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Saldo Siap Pakai',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: mutedText,
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                hidden ? 'Rp ••••••' : formatRupiah(spendable),
                style: TextStyle(
                  fontSize: 31,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                  color: spendable < 0
                      ? const Color(0xFFFDA4AF)
                      : Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              height: 1,
              color: Colors.white.withValues(alpha: 0.14),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _HeroMetric(
                    label: 'Masuk',
                    value: formatDisplayMoney(recap.income, hidden: hidden),
                    labelColor: mutedText,
                    valueColor: incomeText,
                  ),
                ),
                Expanded(
                  child: _HeroMetric(
                    label: 'Keluar',
                    value: formatDisplayMoney(recap.expense, hidden: hidden),
                    labelColor: mutedText,
                    valueColor: expenseText,
                  ),
                ),
                Expanded(
                  child: _HeroMetric(
                    label: 'Total',
                    value: formatDisplayMoney(totalWealth, hidden: hidden),
                    labelColor: mutedText,
                    valueColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: labelColor,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Signature Volt Lime layout: full-bleed acid-lime curved top dome with collapsible flow stats.
class _VoltLimeTopDome extends StatefulWidget {
  const _VoltLimeTopDome({
    required this.store,
    required this.palette,
    required this.recap,
    required this.hidden,
    required this.onOpenSettings,
  });

  final FinanceStore store;
  final AppPalette palette;
  final MonthlyRecap recap;
  final bool hidden;
  final VoidCallback onOpenSettings;

  @override
  State<_VoltLimeTopDome> createState() => _VoltLimeTopDomeState();
}

class _VoltLimeTopDomeState extends State<_VoltLimeTopDome> {
  bool _showFlow = true;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final recap = widget.recap;
    final hidden = widget.hidden;
    final spendable = store.totalSpendableBalance;
    final savedGoals = store.totalSavedInGoals;
    final totalWealth = store.totalWealth;
    final monthLabel = formatMonthLabel(store.currentMonthKey);
    const ink = Color(0xFF0E1608);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFB5E628), Color(0xFFD5F760), Color(0xFFE4FD88)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 42,
                    height: 42,
                    child: Image.asset(
                      'assets/logo_header.png',
                      width: 42,
                      height: 42,
                      fit: BoxFit.contain,
                      color: ink,
                      colorBlendMode: BlendMode.srcIn,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.savings_rounded,
                        size: 30,
                        color: ink,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Catatan Keuangan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 19,
                            height: 1.15,
                            fontWeight: FontWeight.w900,
                            color: ink,
                            letterSpacing: -0.4,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          monthLabel,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: ink.withValues(alpha: 0.68),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: const Color(0xFF141E0C),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: widget.onOpenSettings,
                      child: const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.settings_rounded,
                          size: 20,
                          color: Color(0xFFC6F135),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF15803D),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              'Tabungan ${formatDisplayMoney(savedGoals, hidden: hidden)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () => store.setHideBalance(!hidden),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              hidden
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 20,
                              color: ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Saldo Siap Pakai',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: ink.withValues(alpha: 0.7),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        hidden ? 'Rp ••••••' : formatRupiah(spendable),
                        style: TextStyle(
                          fontSize: 31,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.7,
                          color: spendable < 0 ? const Color(0xFFB91C1C) : ink,
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _showFlow
                          ? Column(
                              children: [
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _VoltDarkPillStat(
                                        label: 'Masuk',
                                        value: formatDisplayMoney(
                                          recap.income,
                                          hidden: hidden,
                                        ),
                                        icon: Icons.south_west_rounded,
                                        iconColor: const Color(0xFFC6F135),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _VoltDarkPillStat(
                                        label: 'Keluar',
                                        value: formatDisplayMoney(
                                          recap.expense,
                                          hidden: hidden,
                                        ),
                                        icon: Icons.north_east_rounded,
                                        iconColor: const Color(0xFFFF7A7A),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF141E0C),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 26,
                                        height: 26,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFC6F135)
                                              .withValues(alpha: 0.16),
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.account_balance_wallet_rounded,
                                          size: 14,
                                          color: Color(0xFFC6F135),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'Total Uang',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xFF9EB386),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          alignment: Alignment.centerRight,
                                          child: Text(
                                            formatDisplayMoney(
                                              totalWealth,
                                              hidden: hidden,
                                            ),
                                            style: const TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w800,
                                              color: Color(0xFFF3F8E9),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // Inside Column bounds so hit-testing always works reliably
        Tooltip(
          message: _showFlow ? 'Sembunyikan ringkasan' : 'Tampilkan ringkasan',
          child: Material(
            color: const Color(0xFFD5F760),
            borderRadius:
                const BorderRadius.vertical(bottom: Radius.circular(14)),
            child: InkWell(
              borderRadius:
                  const BorderRadius.vertical(bottom: Radius.circular(14)),
              onTap: () => setState(() => _showFlow = !_showFlow),
              child: SizedBox(
                width: 56,
                height: 24,
                child: Center(
                  child: AnimatedRotation(
                    turns: _showFlow ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    child: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _VoltDarkPillStat extends StatelessWidget {
  const _VoltDarkPillStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF141E0C),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 14, color: iconColor),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF9EB386),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFF3F8E9),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 4 clean circular fintech quick actions (Keluar, Masuk, Scan, Rutin).
class _QuickActionRow extends StatelessWidget {
  const _QuickActionRow({
    required this.store,
    required this.palette,
  });

  final FinanceStore store;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Row(
      children: [
        Expanded(
          child: _QuickActionBtn(
            palette: p,
            icon: Icons.north_east_rounded,
            label: 'Keluar',
            iconColor: p.expense,
            onTap: () => showAddTransactionSheet(
              context,
              store,
              p,
              initialType: TxType.expense,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionBtn(
            palette: p,
            icon: Icons.south_west_rounded,
            label: 'Masuk',
            iconColor: p.income,
            onTap: () => showAddTransactionSheet(
              context,
              store,
              p,
              initialType: TxType.income,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionBtn(
            palette: p,
            icon: Icons.document_scanner_outlined,
            label: 'Scan',
            iconColor: p.isVoltLime ? const Color(0xFFC6F135) : p.textPrimary,
            onTap: () => showAddTransactionSheet(
              context,
              store,
              p,
              initialType: TxType.expense,
              autoScanSource: ImageSource.camera,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _QuickActionBtn(
            palette: p,
            icon: Icons.bolt_rounded,
            label: 'Rutin',
            highlighted: true,
            onTap: () => _showRecurringQuickSheet(context, store, p),
          ),
        ),
      ],
    );
  }
}

class _QuickActionBtn extends StatelessWidget {
  const _QuickActionBtn({
    required this.palette,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.highlighted = false,
  });

  final AppPalette palette;
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final Color circleBg = highlighted
        ? (p.isSageMint
            ? const Color(0xFF8AE868)
            : p.isVoltLime
                ? const Color(0xFFC6F135)
                : p.accent)
        : p.surface;

    final Color circleFg = highlighted
        ? (p.isSageMint || p.isVoltLime
            ? const Color(0xFF0E1510)
            : p.onAccent)
        : (iconColor ?? p.textPrimary);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: circleBg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: highlighted
                    ? null
                    : Border.all(
                        color: p.border.withValues(alpha: p.isDark ? 0.9 : 0.7),
                      ),
              ),
              child: Icon(icon, size: 22, color: circleFg),
            ),
          ),
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

/// Sleek bottom sheet to 1-tap apply, delete, or add recurring templates anytime.
void _showRecurringQuickSheet(
  BuildContext context,
  FinanceStore store,
  AppPalette palette,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(palette.radius)),
    ),
    builder: (ctx) => ListenableBuilder(
      listenable: store,
      builder: (ctx, _) {
        final templates = store.recurringTemplates;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.textSecondary.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Transaksi Rutin',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                      ThemedPillButton(
                        palette: palette,
                        icon: Icons.add_rounded,
                        label: 'Tambah',
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          showRecurringTemplateDialog(context, store, palette);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (templates.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        'Belum ada transaksi rutin. Tambahkan tagihan rutin atau uang saku agar bisa dicatat 1 tap atau otomatis tiap bulan.',
                        style: TextStyle(
                          fontSize: 13,
                          color: palette.textSecondary,
                        ),
                      ),
                    )
                  else
                    for (final tpl in templates) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceAlt,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              tpl.isAutoScheduled
                                  ? Icons.event_repeat_rounded
                                  : Icons.bolt_rounded,
                              size: 18,
                              color: tpl.type == TxType.income
                                  ? palette.income
                                  : palette.expense,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    tpl.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '${formatRupiah(tpl.amount)} · ${tpl.wallet}${tpl.isAutoScheduled ? " · Tgl ${tpl.autoDay}" : ""}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                final created =
                                    await store.applyRecurringTemplate(tpl.id);
                                if (created == null || !context.mounted) return;
                                Navigator.of(ctx).pop();
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        '${tpl.name} (${formatRupiah(tpl.amount)}) tercatat',
                                      ),
                                      action: SnackBarAction(
                                        label: 'Batal',
                                        onPressed: () =>
                                            store.deleteTransaction(created.id),
                                      ),
                                    ),
                                  );
                              },
                              child: Text(
                                'Catat',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: palette.accent,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: palette.textSecondary,
                              ),
                              onPressed: () =>
                                  store.deleteRecurringTemplate(tpl.id),
                            ),
                          ],
                        ),
                      ),
                    ],
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

class _CompactLimitStrip extends StatelessWidget {
  const _CompactLimitStrip({
    required this.store,
    required this.palette,
    required this.hidden,
  });

  final FinanceStore store;
  final AppPalette palette;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final limit = store.settings.monthlyLimit;
    final spent = store.currentMonthRecap.expense;
    final ratio = store.limitUsageRatio.clamp(0.0, 1.0);
    final pct = (store.limitUsageRatio * 100).round();
    final tone = store.isOverLimit
        ? palette.expense
        : (store.isNearLimit ? palette.warning : palette.income);

    return ThemedCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: () => showSpendingLimitDialog(context, store, palette),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.shield_outlined, size: 16, color: tone),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  store.isOverLimit
                      ? 'Lewat batas ${formatDisplayMoney(spent - limit, hidden: hidden)}'
                      : 'Batas bulan ini · ${formatDisplayMoney(spent, hidden: hidden)} / ${formatDisplayMoney(limit, hidden: hidden)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: store.isOverLimit
                        ? palette.expense
                        : palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$pct%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: tone,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          AnimatedProgressBar(
            value: ratio,
            height: 6,
            color: tone,
            backgroundColor: palette.surfaceAlt,
            palette: palette,
          ),
        ],
      ),
    );
  }
}

class _RecurringQuickStrip extends StatelessWidget {
  const _RecurringQuickStrip({
    required this.store,
    required this.palette,
  });

  final FinanceStore store;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final templates = store.recurringTemplates;
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: templates.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (ctx, i) {
          final tpl = templates[i];
          final tone =
              tpl.type == TxType.income ? palette.income : palette.expense;
          final sched = tpl.isAutoScheduled ? ' · Tgl ${tpl.autoDay}' : '';
          return Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(
                color: palette.border.withValues(alpha: 0.8),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () async {
                    final created = await store.applyRecurringTemplate(tpl.id);
                    if (created == null || !ctx.mounted) return;
                    ScaffoldMessenger.of(ctx)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text(
                            '${tpl.name} (${formatRupiah(tpl.amount)}) tercatat',
                          ),
                          action: SnackBarAction(
                            label: 'Batal',
                            onPressed: () =>
                                store.deleteTransaction(created.id),
                          ),
                        ),
                      );
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tpl.isAutoScheduled
                              ? Icons.event_repeat_rounded
                              : Icons.bolt_rounded,
                          size: 14,
                          color: tone,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${tpl.name} · ${formatRupiahShort(tpl.amount)}$sched',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                InkWell(
                  borderRadius: BorderRadius.circular(99),
                  onTap: () async {
                    final removed = await store.deleteRecurringTemplate(tpl.id);
                    if (removed == null || !ctx.mounted) return;
                    ScaffoldMessenger.of(ctx)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(
                          content: Text('"${removed.name}" dihapus'),
                          action: SnackBarAction(
                            label: 'Batal',
                            onPressed: () =>
                                store.restoreRecurringTemplate(removed),
                          ),
                        ),
                      );
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 10, 8),
                    child: Icon(
                      Icons.close_rounded,
                      size: 14,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CompactDebtStrip extends StatelessWidget {
  const _CompactDebtStrip({
    required this.store,
    required this.palette,
    required this.hidden,
    required this.onTap,
  });

  final FinanceStore store;
  final AppPalette palette;
  final bool hidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final payable = store.totalPayableRemaining;
    final receivable = store.totalReceivableRemaining;
    return ThemedCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      onTap: onTap,
      child: Row(
        children: [
          Icon(Icons.handshake_outlined, size: 18, color: palette.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Utang & Piutang Aktif (${store.activeDebts.length})',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                Text(
                  'Utang ${formatDisplayMoney(payable, hidden: hidden)} · Piutang ${formatDisplayMoney(receivable, hidden: hidden)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(
            Icons.chevron_right_rounded,
            size: 19,
            color: palette.textSecondary,
          ),
        ],
      ),
    );
  }
}

class _AutoRecurringNoticeCard extends StatelessWidget {
  const _AutoRecurringNoticeCard({
    required this.notices,
    required this.palette,
    required this.onDismiss,
  });

  final List<String> notices;
  final AppPalette palette;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return ThemedCard(
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: palette.accent.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.event_repeat_rounded,
              size: 17,
              color: palette.accent,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Transaksi Rutin Otomatis',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Tercatat: ${notices.join(', ')}',
                  style: TextStyle(
                    fontSize: 12,
                    color: palette.textSecondary,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(99),
            onTap: onDismiss,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.close_rounded,
                size: 18,
                color: palette.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Balanced 2-col / odd-full Kantong grid.
class _WalletSection extends StatelessWidget {
  const _WalletSection({
    required this.store,
    required this.palette,
    required this.hidden,
  });

  final FinanceStore store;
  final AppPalette palette;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final wallets = store.wallets;
    final balances = [for (final w in wallets) store.walletBalance(w)];
    final totalPos = balances.where((b) => b > 0).fold<int>(0, (a, b) => a + b);

    final rows = <Widget>[];
    for (var i = 0; i < wallets.length; i += 2) {
      final hasRight = i + 1 < wallets.length;
      if (hasRight) {
        rows.add(
          Row(
            children: [
              Expanded(
                child: _WalletCard(
                  name: wallets[i],
                  balance: balances[i],
                  share: totalPos > 0
                      ? (balances[i] / totalPos).clamp(0.0, 1.0)
                      : 0.0,
                  palette: palette,
                  hidden: hidden,
                  fullWidth: false,
                  onTap: () => showManageWalletsDialog(context, store, palette),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _WalletCard(
                  name: wallets[i + 1],
                  balance: balances[i + 1],
                  share: totalPos > 0
                      ? (balances[i + 1] / totalPos).clamp(0.0, 1.0)
                      : 0.0,
                  palette: palette,
                  hidden: hidden,
                  fullWidth: false,
                  onTap: () => showManageWalletsDialog(context, store, palette),
                ),
              ),
            ],
          ),
        );
      } else {
        rows.add(
          _WalletCard(
            name: wallets[i],
            balance: balances[i],
            share:
                totalPos > 0 ? (balances[i] / totalPos).clamp(0.0, 1.0) : 0.0,
            palette: palette,
            hidden: hidden,
            fullWidth: true,
            onTap: () => showManageWalletsDialog(context, store, palette),
          ),
        );
      }
      if (i + 2 < wallets.length) {
        rows.add(const SizedBox(height: 10));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          palette: palette,
          title: 'Kantong',
          actionLabel: 'Atur',
          onAction: () => showManageWalletsDialog(context, store, palette),
        ),
        const SizedBox(height: 10),
        ...rows,
      ],
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.name,
    required this.balance,
    required this.share,
    required this.palette,
    required this.hidden,
    required this.fullWidth,
    required this.onTap,
  });

  final String name;
  final int balance;
  final double share;
  final AppPalette palette;
  final bool hidden;
  final bool fullWidth;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final Color badgeBg = p.isSageMint
        ? const Color(0xFF0E1510)
        : p.isVoltLime
            ? const Color(0xFF1F2F14)
            : p.surfaceAlt;
    final Color badgeFg = p.isSageMint
        ? const Color(0xFF8AE868)
        : p.isVoltLime
            ? const Color(0xFFC6F135)
            : p.accent;
    final Color barColor = balance < 0
        ? p.expense
        : (p.isSageMint ? const Color(0xFF4BB543) : p.accent);

    if (fullWidth) {
      return ThemedCard(
        palette: p,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        onTap: onTap,
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: badgeBg,
                shape: BoxShape.circle,
              ),
              child: Icon(iconForWallet(name), size: 18, color: badgeFg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        formatDisplayMoney(balance, hidden: hidden),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: balance < 0 ? p.expense : p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AnimatedProgressBar(
                    value: share,
                    height: 5,
                    backgroundColor: p.surfaceAlt,
                    color: barColor,
                    palette: p,
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SizedBox(
      height: 100,
      child: ThemedCard(
        palette: p,
        padding: const EdgeInsets.all(13),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: badgeBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(iconForWallet(name), size: 16, color: badgeFg),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatDisplayMoney(balance, hidden: hidden),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: balance < 0 ? p.expense : p.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            AnimatedProgressBar(
              value: share,
              height: 4.5,
              backgroundColor: p.surfaceAlt,
              color: barColor,
              palette: p,
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RENCANA (GOALS + DEBTS + BUDGET/RECURRING PAGE)
// ─────────────────────────────────────────────────────────────────────────────

class GoalsPage extends StatefulWidget {
  const GoalsPage({
    super.key,
    required this.store,
    required this.palette,
    required this.onOpenSettings,
  });

  final FinanceStore store;
  final AppPalette palette;
  final VoidCallback onOpenSettings;

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  int _section = 0; // 0 = Target, 1 = Utang, 2 = Anggaran (Batas & Rutin)
  bool _showSettledDebts = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final p = widget.palette;
    final goals = store.goals;
    final hidden = store.settings.hideBalance;
    final debts = store.debts
        .where((d) => _showSettledDebts ? d.isSettled : !d.isSettled)
        .toList();

    final title = _section == 0
        ? 'Target Tabungan'
        : (_section == 1 ? 'Utang & Piutang' : 'Batas & Rutin');

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 112),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            if (_section != 2)
              ThemedPillButton(
                palette: p,
                icon: Icons.add_rounded,
                label: 'Baru',
                onPressed: () => _section == 0
                    ? showGoalFormDialog(context, store, p)
                    : showDebtFormDialog(context, store, p),
              ),
          ],
        ),
        const SizedBox(height: 14),
        // Clean 3-tab planner switcher: Target | Utang | Anggaran
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              Expanded(
                child: _SegmentItem(
                  palette: p,
                  label: 'Target (${goals.length})',
                  selected: _section == 0,
                  activeColor: p.accent,
                  onTap: () => setState(() => _section = 0),
                ),
              ),
              Expanded(
                child: _SegmentItem(
                  palette: p,
                  label: 'Utang (${store.activeDebts.length})',
                  selected: _section == 1,
                  activeColor: p.accent,
                  onTap: () => setState(() => _section = 1),
                ),
              ),
              Expanded(
                child: _SegmentItem(
                  palette: p,
                  label: 'Anggaran',
                  selected: _section == 2,
                  activeColor: p.accent,
                  onTap: () => setState(() => _section = 2),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (_section == 0) ...[
          ThemedCard(
            palette: p,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Terkumpul',
                        style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatDisplayMoney(
                            store.totalSavedInGoals,
                            hidden: hidden,
                          ),
                          style: TextStyle(
                            fontSize: 25,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    '${goals.length} target',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (goals.isEmpty)
            ThemedCard(
              palette: p,
              onTap: () => showGoalFormDialog(context, store, p),
              child: Column(
                children: [
                  Icon(
                    Icons.savings_outlined,
                    size: 36,
                    color: p.textSecondary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Belum ada target tabungan',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Tap untuk buat target pertama kamu.',
                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                  ),
                ],
              ),
            )
          else
            for (final g in goals) ...[
              _GoalDetailCard(
                goal: g,
                store: store,
                palette: p,
                hidden: hidden,
              ),
              const SizedBox(height: 12),
            ],
        ] else if (_section == 1) ...[
          ThemedCard(
            palette: p,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Utang',
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatDisplayMoney(
                            store.totalPayableRemaining,
                            hidden: hidden,
                          ),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: p.expense,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 1,
                  height: 36,
                  color: p.border.withValues(alpha: 0.6),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Total Piutang',
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatDisplayMoney(
                            store.totalReceivableRemaining,
                            hidden: hidden,
                          ),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: p.income,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ColorSelectPill(
                  palette: p,
                  label: 'Belum Lunas',
                  selected: !_showSettledDebts,
                  compact: true,
                  onTap: () => setState(() => _showSettledDebts = false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ColorSelectPill(
                  palette: p,
                  label: 'Sudah Lunas',
                  selected: _showSettledDebts,
                  compact: true,
                  onTap: () => setState(() => _showSettledDebts = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (debts.isEmpty)
            ThemedCard(
              palette: p,
              child: Column(
                children: [
                  Icon(
                    Icons.handshake_outlined,
                    size: 36,
                    color: p.textSecondary,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _showSettledDebts
                        ? 'Belum ada catatan yang lunas'
                        : 'Belum ada utang atau piutang aktif',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: p.textPrimary,
                    ),
                  ),
                ],
              ),
            )
          else
            for (final d in debts) ...[
              _DebtCard(
                debt: d,
                store: store,
                palette: p,
                hidden: hidden,
              ),
              const SizedBox(height: 12),
            ],
        ] else ...[
          // Sub-tab 2: Anggaran (Batas Pengeluaran + Transaksi Rutin)
          _SpendingLimitCard(store: store, palette: p, hidden: hidden),
          const SizedBox(height: 18),
          _SectionHeader(
            palette: p,
            title: 'Transaksi Rutin',
            actionLabel: '+ Tambah',
            onAction: () => showRecurringTemplateDialog(context, store, p),
          ),
          const SizedBox(height: 8),
          if (store.recurringTemplates.isEmpty)
            ThemedCard(
              palette: p,
              onTap: () => showRecurringTemplateDialog(context, store, p),
              child: Row(
                children: [
                  Icon(Icons.bolt_rounded, size: 20, color: p.accent),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Belum ada transaksi rutin. Tap untuk buat jadwal otomatis atau tombol 1-tap.',
                      style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                    ),
                  ),
                ],
              ),
            )
          else
            ThemedCard(
              palette: p,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < store.recurringTemplates.length; i++) ...[
                    _RecurringManageRow(
                      tpl: store.recurringTemplates[i],
                      store: store,
                      palette: p,
                    ),
                    if (i < store.recurringTemplates.length - 1)
                      Divider(
                        height: 1,
                        color: p.border.withValues(alpha: 0.45),
                      ),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _GoalDetailCard extends StatelessWidget {
  const _GoalDetailCard({
    required this.goal,
    required this.store,
    required this.palette,
    required this.hidden,
  });

  final SavingGoal goal;
  final FinanceStore store;
  final AppPalette palette;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final barColor = goal.isCompleted
        ? p.income
        : (p.isSageMint ? const Color(0xFF4BB543) : p.accent);

    return ThemedCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      goal.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    if (goal.note.isNotEmpty)
                      Text(
                        goal.note,
                        style: TextStyle(fontSize: 12, color: p.textSecondary),
                      ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'edit') {
                    await showGoalFormDialog(context, store, p, editing: goal);
                  } else if (action == 'delete') {
                    await store.deleteGoal(goal.id);
                  }
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${formatDisplayMoney(goal.savedAmount, hidden: hidden)} / ${formatDisplayMoney(goal.targetAmount, hidden: hidden)}',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: goal.isCompleted ? p.income : p.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(goal.progress * 100).round()}%',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: barColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          AnimatedProgressBar(
            value: goal.progress,
            height: 8,
            backgroundColor: p.surfaceAlt,
            color: barColor,
            palette: p,
          ),
          const SizedBox(height: 8),
          Text(
            goal.isCompleted
                ? 'Target tercapai!'
                : 'Sisa ${formatDisplayMoney(goal.remaining, hidden: hidden)}',
            style: TextStyle(
              fontSize: 12,
              color: goal.isCompleted ? p.income : p.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ThemedPillButton(
                  palette: p,
                  label: '+ Setor',
                  onPressed: () => showAdjustGoalDialog(
                    context,
                    store,
                    p,
                    goal,
                    isDeposit: true,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ThemedPillButton(
                  palette: p,
                  secondary: true,
                  label: '- Tarik',
                  onPressed: goal.savedAmount <= 0
                      ? null
                      : () => showAdjustGoalDialog(
                            context,
                            store,
                            p,
                            goal,
                            isDeposit: false,
                          ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SpendingLimitCard extends StatelessWidget {
  const _SpendingLimitCard({
    required this.store,
    required this.palette,
    required this.hidden,
  });

  final FinanceStore store;
  final AppPalette palette;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final enabled = store.settings.limitEnabled;
    final limit = store.settings.monthlyLimit;
    final spent = store.currentMonthRecap.expense;
    final ratio = store.limitUsageRatio.clamp(0.0, 1.0);
    final barColor = store.isOverLimit
        ? p.expense
        : (store.isNearLimit ? p.warning : p.income);

    return ThemedCard(
      palette: p,
      onTap: () => showSpendingLimitDialog(context, store, p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.shield_outlined, size: 18, color: p.accent),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Batas Pengeluaran Bulanan',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      enabled ? 'Tap kartu untuk ubah nominal' : 'Nonaktif',
                      style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              Switch.adaptive(
                value: enabled,
                onChanged: (v) => store.setSpendingLimit(enabled: v),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: !enabled
                ? const SizedBox.shrink()
                : limit <= 0
                    ? Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          'Tap untuk atur nominal batas bulanan.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: p.accent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '${formatDisplayMoney(spent, hidden: hidden)} / ${formatDisplayMoney(limit, hidden: hidden)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '${(store.limitUsageRatio * 100).round()}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: barColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          AnimatedProgressBar(
                            value: ratio,
                            height: 8,
                            backgroundColor: p.surfaceAlt,
                            color: barColor,
                            palette: p,
                          ),
                          const SizedBox(height: 7),
                          Text(
                            store.isOverLimit
                                ? 'Lewat batas ${formatDisplayMoney(spent - limit, hidden: hidden)}'
                                : 'Saran harian: ${formatDisplayMoney(store.dailyBudgetSuggestion, hidden: hidden)}/hari',
                            style: TextStyle(
                              fontSize: 12,
                              color: store.isOverLimit
                                  ? p.expense
                                  : p.textSecondary,
                            ),
                          ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}

class _RecurringManageRow extends StatelessWidget {
  const _RecurringManageRow({
    required this.tpl,
    required this.store,
    required this.palette,
  });

  final RecurringTemplate tpl;
  final FinanceStore store;
  final AppPalette palette;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final tone = tpl.type == TxType.income ? p.income : p.expense;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: tone.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              tpl.isAutoScheduled
                  ? Icons.event_repeat_rounded
                  : Icons.bolt_rounded,
              size: 17,
              color: tone,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tpl.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  '${formatRupiah(tpl.amount)} · ${tpl.wallet} · ${tpl.isAutoScheduled ? "Otomatis tgl ${tpl.autoDay}" : "Manual"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: p.textSecondary),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () async {
              final created = await store.applyRecurringTemplate(tpl.id);
              if (created == null || !context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text(
                      '${tpl.name} (${formatRupiah(tpl.amount)}) tercatat',
                    ),
                    action: SnackBarAction(
                      label: 'Batal',
                      onPressed: () => store.deleteTransaction(created.id),
                    ),
                  ),
                );
            },
            child: Text(
              'Catat',
              style: TextStyle(fontWeight: FontWeight.w700, color: p.accent),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: p.textSecondary,
            ),
            onPressed: () async {
              final removed = await store.deleteRecurringTemplate(tpl.id);
              if (removed == null || !context.mounted) return;
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(
                    content: Text('"${removed.name}" dihapus'),
                    action: SnackBarAction(
                      label: 'Batal',
                      onPressed: () => store.restoreRecurringTemplate(removed),
                    ),
                  ),
                );
            },
          ),
        ],
      ),
    );
  }
}

class _DebtCard extends StatelessWidget {
  const _DebtCard({
    required this.debt,
    required this.store,
    required this.palette,
    required this.hidden,
  });

  final DebtItem debt;
  final FinanceStore store;
  final AppPalette palette;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final isPayable = debt.type == DebtType.payable;
    final tone = isPayable ? p.expense : p.income;

    return ThemedCard(
      palette: p,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  debt.type.label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: tone,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  debt.person,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: p.textSecondary,
                ),
                tooltip: 'Hapus',
                onPressed: () async {
                  final removed = await store.deleteDebt(debt.id);
                  if (removed == null || !context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          '${removed.type.label} ${removed.person} dihapus',
                        ),
                        action: SnackBarAction(
                          label: 'Batal',
                          onPressed: () => store.restoreDebt(removed),
                        ),
                      ),
                    );
                },
              ),
            ],
          ),
          if (debt.note.isNotEmpty || debt.dueDate != null) ...[
            const SizedBox(height: 3),
            Text(
              [
                if (debt.note.isNotEmpty) debt.note,
                if (debt.dueDate != null)
                  'Jatuh tempo ${formatShortDate(debt.dueDate!)}',
              ].join(' · '),
              style: TextStyle(fontSize: 12, color: p.textSecondary),
            ),
          ],
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    debt.isSettled
                        ? 'Lunas (${formatDisplayMoney(debt.amount, hidden: hidden)})'
                        : 'Sisa ${formatDisplayMoney(debt.remaining, hidden: hidden)}',
                    style: TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: debt.isSettled ? p.income : tone,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${(debt.progress * 100).round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          AnimatedProgressBar(
            value: debt.progress,
            height: 7,
            backgroundColor: p.surfaceAlt,
            color: debt.isSettled ? p.income : tone,
            palette: p,
          ),
          if (!debt.isSettled) ...[
            const SizedBox(height: 11),
            SizedBox(
              width: double.infinity,
              child: ThemedPillButton(
                palette: p,
                label: isPayable ? 'Bayar / Cicil' : 'Terima / Cicil',
                onPressed: () => showPayDebtDialog(context, store, p, debt),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// REKAP (MONTHLY ANALYTICS PAGE)
// ─────────────────────────────────────────────────────────────────────────────

class RecapPage extends StatefulWidget {
  const RecapPage({
    super.key,
    required this.store,
    required this.palette,
    required this.onOpenSettings,
  });

  final FinanceStore store;
  final AppPalette palette;
  final VoidCallback onOpenSettings;

  @override
  State<RecapPage> createState() => _RecapPageState();
}

class _RecapPageState extends State<RecapPage> {
  String? _selectedMonth;
  bool _exporting = false;

  Future<void> _quickExport(String monthKey, {required bool isPdf}) async {
    setState(() => _exporting = true);
    try {
      await exportAndShareReport(
        widget.store,
        isPdf: isPdf,
        monthKey: monthKey,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final months = widget.store.availableMonths;
    final activeMonth =
        (_selectedMonth != null && months.contains(_selectedMonth))
            ? _selectedMonth!
            : months.first;
    final idx = months.indexOf(activeMonth);
    final recap = widget.store.recapForMonth(activeMonth);
    final p = widget.palette;
    final hidden = widget.store.settings.hideBalance;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 112),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Rekap Bulanan',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                  color: p.textPrimary,
                ),
              ),
            ),
            PopupMenuButton<String>(
              enabled: !_exporting,
              tooltip: 'Ekspor',
              onSelected: (v) => _quickExport(activeMonth, isPdf: v == 'pdf'),
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'excel', child: Text('Excel (.xlsx)')),
                PopupMenuItem(value: 'pdf', child: Text('PDF (.pdf)')),
              ],
              child: ThemedCard(
                palette: p,
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.file_download_outlined,
                      size: 17,
                      color: p.accent,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _exporting ? 'Proses...' : 'Ekspor',
                      style: TextStyle(
                        fontSize: 12.5,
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
        const SizedBox(height: 14),
        // Month switcher pill
        ThemedCard(
          palette: p,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: [
              IconButton(
                onPressed: idx < months.length - 1
                    ? () => setState(() => _selectedMonth = months[idx + 1])
                    : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      formatMonthLabel(activeMonth),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      '${recap.txCount} transaksi',
                      style: TextStyle(fontSize: 12, color: p.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: idx > 0
                    ? () => setState(() => _selectedMonth = months[idx - 1])
                    : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // Clean 2x2 summary grid
        Row(
          children: [
            Expanded(
              child: _StatTileCard(
                palette: p,
                label: 'Pemasukan',
                value: formatDisplayMoney(recap.income, hidden: hidden),
                color: p.income,
                icon: Icons.south_west_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTileCard(
                palette: p,
                label: 'Pengeluaran',
                value: formatDisplayMoney(recap.expense, hidden: hidden),
                color: p.expense,
                icon: Icons.north_east_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _StatTileCard(
                palette: p,
                label: 'Selisih Bulan',
                value: formatDisplayMoney(
                  recap.netSaving,
                  hidden: hidden,
                  showPlus: true,
                ),
                color: recap.netSaving >= 0 ? p.income : p.expense,
                icon: Icons.trending_up_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _StatTileCard(
                palette: p,
                label: 'Total Tabungan',
                value: formatDisplayMoney(
                  widget.store.totalSavedInGoals,
                  hidden: hidden,
                ),
                color: p.accent,
                icon: Icons.savings_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CollapsibleChartCard(
          palette: p,
          title: 'Grafik Pengeluaran',
          subtitle: formatMonthLabel(activeMonth),
          initiallyExpanded: true,
          child: CategoryDonutChart(
            palette: p,
            byCategory: recap.expenseByCategory,
            totalExpense: recap.expense,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          'Rincian Kategori',
          style: TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 10),
        if (recap.expenseByCategory.isEmpty)
          ThemedCard(
            palette: p,
            child: Text(
              'Belum ada pengeluaran di bulan ini.',
              style: TextStyle(color: p.textSecondary, fontSize: 13.5),
            ),
          )
        else
          ThemedCard(
            palette: p,
            child: Column(
              children: [
                for (var i = 0; i < recap.expenseByCategory.length; i++) ...[
                  _CategoryBar(
                    palette: p,
                    category: recap.expenseByCategory.keys.elementAt(i),
                    amount: recap.expenseByCategory.values.elementAt(i),
                    totalExpense: recap.expense,
                    color: chartPalette[i % chartPalette.length],
                    hidden: hidden,
                  ),
                  if (i < recap.expenseByCategory.length - 1)
                    const SizedBox(height: 14),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _StatTileCard extends StatelessWidget {
  const _StatTileCard({
    required this.palette,
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final AppPalette palette;
  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return ThemedCard(
      palette: palette,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 14, color: color),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.palette,
    required this.category,
    required this.amount,
    required this.totalExpense,
    required this.color,
    required this.hidden,
  });

  final AppPalette palette;
  final String category;
  final int amount;
  final int totalExpense;
  final Color color;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final share =
        totalExpense <= 0 ? 0.0 : (amount / totalExpense).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              iconForCategory(category, TxType.expense),
              size: 16,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                category,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textPrimary,
                ),
              ),
            ),
            Text(
              '${formatDisplayMoney(amount, hidden: hidden)} (${(share * 100).round()}%)',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        AnimatedProgressBar(
          value: share,
          height: 6.5,
          backgroundColor: palette.surfaceAlt,
          color: color,
          palette: palette,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// RIWAYAT (DATE-GROUPED HISTORY PAGE)
// ─────────────────────────────────────────────────────────────────────────────

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key, required this.store, required this.palette});

  final FinanceStore store;
  final AppPalette palette;

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  final _searchCtrl = TextEditingController();
  String? _monthFilter;
  TxType? _typeFilter;
  String? _walletFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _dayHeaderLabel(DateTime date) {
    final now = widget.store.now;
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Hari Ini';
    if (diff == 1) return 'Kemarin';
    return formatShortDate(date);
  }

  void _openFilterSheet(
    BuildContext context,
    AppPalette p,
    List<String> months,
    List<String> wallets,
  ) {
    var tempMonth = _monthFilter;
    var tempWallet = _walletFilter;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(p.radius)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: p.textSecondary.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(
                        'Filter Riwayat',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (tempMonth != null || tempWallet != null)
                        TextButton(
                          onPressed: () => setLocal(() {
                            tempMonth = null;
                            tempWallet = null;
                          }),
                          child:
                              Text('Reset', style: TextStyle(color: p.expense)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Periode Bulan',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ColorSelectPill(
                        palette: p,
                        label: 'Semua Bulan',
                        selected: tempMonth == null,
                        compact: true,
                        onTap: () => setLocal(() => tempMonth = null),
                      ),
                      for (final m in months)
                        ColorSelectPill(
                          palette: p,
                          label: formatMonthLabel(m),
                          selected: tempMonth == m,
                          compact: true,
                          onTap: () => setLocal(() => tempMonth = m),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Kantong',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ColorSelectPill(
                        palette: p,
                        label: 'Semua Kantong',
                        selected: tempWallet == null,
                        compact: true,
                        onTap: () => setLocal(() => tempWallet = null),
                      ),
                      for (final w in wallets)
                        ColorSelectPill(
                          palette: p,
                          icon: iconForWallet(w),
                          label: w,
                          selected: tempWallet == w,
                          compact: true,
                          onTap: () => setLocal(() => tempWallet = w),
                        ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  ThemedPillButton(
                    palette: p,
                    label: 'Terapkan',
                    icon: Icons.check_rounded,
                    onPressed: () {
                      setState(() {
                        _monthFilter = tempMonth;
                        _walletFilter = tempWallet;
                      });
                      Navigator.of(ctx).pop();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final months = widget.store.availableMonths;
    final wallets = widget.store.wallets;
    if (_monthFilter != null && !months.contains(_monthFilter)) {
      _monthFilter = null;
    }
    if (_walletFilter != null && !wallets.contains(_walletFilter)) {
      _walletFilter = null;
    }
    final items = widget.store.transactionsFor(
      monthKey: _monthFilter,
      type: _typeFilter,
      wallet: _walletFilter,
      query: _searchCtrl.text,
    );
    final p = widget.palette;
    final hidden = widget.store.settings.hideBalance;
    final activeExtraFilters =
        (_monthFilter != null ? 1 : 0) + (_walletFilter != null ? 1 : 0);

    // Group transactions cleanly by calendar date
    final grouped = <String, List<TxItem>>{};
    for (final tx in items) {
      final key = _dayHeaderLabel(tx.date);
      grouped.putIfAbsent(key, () => []).add(tx);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 112),
      children: [
        Text(
          'Riwayat',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: 'Cari transaksi...',
                  prefixIcon: Icon(Icons.search_rounded, color: p.textSecondary),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                        )
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: 10),
            ThemedCard(
              palette: p,
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
              onTap: () => _openFilterSheet(context, p, months, wallets),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: activeExtraFilters > 0 ? p.accent : p.textPrimary,
                  ),
                  if (activeExtraFilters > 0) ...[
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: p.accent,
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '$activeExtraFilters',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: p.onAccent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.border.withValues(alpha: 0.7)),
          ),
          child: Row(
            children: [
              for (final seg in const [
                (null, 'Semua'),
                (TxType.income, 'Masuk'),
                (TxType.expense, 'Keluar'),
              ])
                Expanded(
                  child: _SegmentItem(
                    palette: p,
                    label: seg.$2,
                    selected: _typeFilter == seg.$1,
                    activeColor: seg.$1 == TxType.income
                        ? p.income
                        : (seg.$1 == TxType.expense ? p.expense : p.accent),
                    onTap: () => setState(() => _typeFilter = seg.$1),
                  ),
                ),
            ],
          ),
        ),
        if (activeExtraFilters > 0) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(Icons.filter_alt_outlined, size: 15, color: p.accent),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  [
                    if (_monthFilter != null) formatMonthLabel(_monthFilter!),
                    ?_walletFilter,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () => setState(() {
                  _monthFilter = null;
                  _walletFilter = null;
                }),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    'Reset',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.expense,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        CollapsibleChartCard(
          palette: p,
          title: 'Grafik Arus Kas',
          subtitle: '${items.length} transaksi',
          initiallyExpanded: false,
          child: HistoryFlowChart(palette: p, transactions: items),
        ),
        const SizedBox(height: 14),
        if (items.isEmpty)
          ThemedCard(
            palette: p,
            child: Text(
              'Belum ada transaksi pada filter ini.',
              style: TextStyle(color: p.textSecondary, fontSize: 13.5),
            ),
          )
        else
          for (final entry in grouped.entries) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 8, top: 4),
              child: Text(
                entry.key,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.textSecondary,
                ),
              ),
            ),
            ThemedCard(
              palette: p,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: Column(
                children: [
                  for (var i = 0; i < entry.value.length; i++) ...[
                    _TxRow(
                      tx: entry.value[i],
                      palette: p,
                      hidden: hidden,
                      showDate: false,
                      onTap: () => showAddTransactionSheet(
                        context,
                        widget.store,
                        p,
                        editing: entry.value[i],
                      ),
                      onDelete: () =>
                          _deleteWithUndo(context, widget.store, entry.value[i]),
                    ),
                    if (i < entry.value.length - 1)
                      Divider(
                        height: 1,
                        color: p.border.withValues(alpha: 0.45),
                      ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// SHARED CLEAN BUILDING BLOCKS
// ─────────────────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.palette,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final AppPalette palette;
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: palette.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onAction,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Text(
              actionLabel,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: palette.isSageMint
                    ? const Color(0xFF2B6E2A)
                    : palette.accent,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TxRow extends StatelessWidget {
  const _TxRow({
    required this.tx,
    required this.palette,
    required this.hidden,
    required this.onTap,
    required this.onDelete,
    this.showDate = true,
  });

  final TxItem tx;
  final AppPalette palette;
  final bool hidden;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final isIncome = tx.type == TxType.income;
    final color = isIncome ? palette.income : palette.expense;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                shape: BoxShape.circle,
              ),
              child: Icon(
                iconForCategory(tx.category, tx.type),
                size: 18,
                color: color,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.note.isNotEmpty ? tx.note : tx.category,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: palette.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    showDate
                        ? '${tx.category} · ${tx.wallet} · ${formatShortDate(tx.date)}'
                        : '${tx.category} · ${tx.wallet}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              hidden
                  ? 'Rp ••••'
                  : '${isIncome ? '+' : '-'}${formatRupiah(tx.amount)}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13.5,
                color: color,
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: palette.textSecondary,
              ),
              tooltip: 'Hapus',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _deleteWithUndo(
  BuildContext context,
  FinanceStore store,
  TxItem tx,
) async {
  final removed = await store.deleteTransaction(tx.id);
  if (removed == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('"${removed.category}" dihapus'),
        action: SnackBarAction(
          label: 'Batal',
          onPressed: () => store.restoreTransaction(removed),
        ),
      ),
    );
}

class _SegmentItem extends StatelessWidget {
  const _SegmentItem({
    required this.palette,
    required this.label,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final AppPalette palette;
  final String label;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selectedFg = activeColor == palette.accent
        ? palette.onAccent
        : (activeColor.computeLuminance() > 0.55
            ? const Color(0xFF0E1510)
            : Colors.white);

    return Material(
      color: selected ? activeColor : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? selectedFg : palette.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
