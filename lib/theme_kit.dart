import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models.dart';

/// Unified modern fintech palette across LokaSaku's 4 curated themes.
class AppPalette {
  const AppPalette({
    required this.mode,
    required this.brightness,
    required this.background,
    required this.surface,
    required this.surfaceAlt,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.onAccent,
    required this.highlight,
    required this.income,
    required this.expense,
    required this.warning,
    required this.border,
    required this.radius,
  });

  final AppThemeMode mode;
  final Brightness brightness;
  final Color background;
  final Color surface;
  final Color surfaceAlt;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color onAccent;
  final Color highlight;
  final Color income;
  final Color expense;
  final Color warning;
  final Color border;
  final double radius;

  bool get isSageMint => mode == AppThemeMode.sageMint;
  bool get isLightClean => mode == AppThemeMode.lightClean;
  bool get isVoltLime => mode == AppThemeMode.voltLime;
  bool get isCute => mode == AppThemeMode.cute;
  bool get isDark => brightness == Brightness.dark;

  static AppPalette of(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.sageMint:
        return const AppPalette(
          mode: AppThemeMode.sageMint,
          brightness: Brightness.light,
          background: Color(0xFFDDE6DD),
          surface: Color(0xFFFFFFFF),
          surfaceAlt: Color(0xFFEEF3ED),
          textPrimary: Color(0xFF0E1510),
          textSecondary: Color(0xFF5D6B5F),
          accent: Color(0xFF101712),
          onAccent: Color(0xFF9AF06C),
          highlight: Color(0xFF8AE868),
          income: Color(0xFF16A34A),
          expense: Color(0xFFE11D48),
          warning: Color(0xFFD97706),
          border: Color(0xFFC9D8C9),
          radius: 22,
        );
      case AppThemeMode.lightClean:
        return const AppPalette(
          mode: AppThemeMode.lightClean,
          brightness: Brightness.light,
          background: Color(0xFFF4F6F9),
          surface: Color(0xFFFFFFFF),
          surfaceAlt: Color(0xFFEEF2F6),
          textPrimary: Color(0xFF0F172A),
          textSecondary: Color(0xFF64748B),
          accent: Color(0xFF0F172A),
          onAccent: Colors.white,
          highlight: Color(0xFF10B981),
          income: Color(0xFF059669),
          expense: Color(0xFFE11D48),
          warning: Color(0xFFD97706),
          border: Color(0xFFE2E8F0),
          radius: 20,
        );
      case AppThemeMode.voltLime:
        return const AppPalette(
          mode: AppThemeMode.voltLime,
          brightness: Brightness.dark,
          background: Color(0xFF0A1105),
          surface: Color(0xFF141E0C),
          surfaceAlt: Color(0xFF1E2D13),
          textPrimary: Color(0xFFF3F8E9),
          textSecondary: Color(0xFF9BB084),
          accent: Color(0xFFC6F135),
          onAccent: Color(0xFF0C1406),
          highlight: Color(0xFFC6F135),
          income: Color(0xFFA3E635),
          expense: Color(0xFFFF7A7A),
          warning: Color(0xFFFACC15),
          border: Color(0xFF283B1A),
          radius: 22,
        );
      case AppThemeMode.cute:
        return const AppPalette(
          mode: AppThemeMode.cute,
          brightness: Brightness.light,
          background: Color(0xFFFFF2F7),
          surface: Color(0xFFFFFFFF),
          surfaceAlt: Color(0xFFFFE6F0),
          textPrimary: Color(0xFF35193D),
          textSecondary: Color(0xFF8A6594),
          accent: Color(0xFFE84382),
          onAccent: Colors.white,
          highlight: Color(0xFFFF85B3),
          income: Color(0xFF0D9488),
          expense: Color(0xFFE11D48),
          warning: Color(0xFFD97706),
          border: Color(0xFFF8C6DC),
          radius: 24,
        );
    }
  }

  ThemeData toMaterialTheme() {
    final scheme = ColorScheme.fromSeed(
      seedColor: isLightClean ? const Color(0xFF0F172A) : accent,
      brightness: brightness,
      primary: accent,
      surface: surface,
    );
    final baseText = ThemeData(brightness: brightness).textTheme.apply(
          bodyColor: textPrimary,
          displayColor: textPrimary,
        );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      fontFamilyFallback: const ['Roboto', 'sans-serif'],
      textTheme: baseText,
      chipTheme: ChipThemeData(
        showCheckmark: false,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceAlt,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: border, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: border.withValues(alpha: isDark ? 0.85 : 0.75),
            width: 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: accent, width: 1.6),
        ),
        labelStyle: TextStyle(color: textSecondary),
        hintStyle: TextStyle(color: textSecondary.withValues(alpha: 0.7)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        backgroundColor: isVoltLime
            ? const Color(0xFF1A2810)
            : isCute
                ? const Color(0xFF35193D)
                : const Color(0xFF101611),
        contentTextStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Color(0xFFF8FAFC),
        ),
        actionTextColor: isVoltLime
            ? const Color(0xFFC6F135)
            : isSageMint
                ? const Color(0xFF8AE868)
                : isCute
                    ? const Color(0xFFFF85B3)
                    : const Color(0xFF34D399),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: highlight.withValues(alpha: 0.4),
            width: 1,
          ),
        ),
      ),
    );
  }
}

/// Formats raw digits into Indonesian thousand-separated string (e.g. 250.000).
class RupiahInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    final oldDigits = oldValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    // If user hit backspace on a '.' thousand separator, delete the digit before it.
    if (newValue.text.length < oldValue.text.length &&
        digits == oldDigits &&
        digits.isNotEmpty) {
      final cursor =
          newValue.selection.baseOffset.clamp(0, newValue.text.length);
      final digitsBefore = newValue.text
          .substring(0, cursor)
          .replaceAll(RegExp(r'[^0-9]'), '')
          .length;
      if (digitsBefore > 0 && digitsBefore <= digits.length) {
        digits = digits.substring(0, digitsBefore - 1) +
            digits.substring(digitsBefore);
      } else {
        digits = digits.substring(0, digits.length - 1);
      }
    }

    if (digits.isEmpty) {
      return const TextEditingValue(text: '');
    }
    final limited = digits.length > 12 ? digits.substring(0, 12) : digits;
    final parsed = int.tryParse(limited) ?? 0;
    if (parsed == 0) {
      return const TextEditingValue(text: '');
    }
    final formatted = formatRupiahDigits(parsed);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// Crisp live nominal indicator under Rupiah inputs.
class RupiahIndicatorBox extends StatelessWidget {
  const RupiahIndicatorBox({
    super.key,
    required this.palette,
    required this.amount,
    required this.contextLabel,
    this.highlightColor,
    this.warningText,
  });

  final AppPalette palette;
  final int amount;
  final String contextLabel;
  final Color? highlightColor;
  final String? warningText;

  @override
  Widget build(BuildContext context) {
    final tone = highlightColor ?? palette.accent;
    final hasAmount = amount > 0;
    final badgeFg = tone.computeLuminance() > 0.55 ? Colors.black : Colors.white;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: hasAmount
            ? tone.withValues(alpha: palette.isDark ? 0.16 : 0.1)
            : palette.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasAmount
              ? tone.withValues(alpha: 0.4)
              : palette.border.withValues(alpha: 0.7),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  hasAmount
                      ? '$contextLabel · ${formatRupiah(amount)}'
                      : 'Nominal: Rp 0',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: hasAmount
                        ? palette.textPrimary
                        : palette.textSecondary,
                  ),
                ),
              ),
              if (hasAmount)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: tone,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    formatRupiahReadable(amount),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: badgeFg,
                    ),
                  ),
                ),
            ],
          ),
          if (warningText != null) ...[
            const SizedBox(height: 4),
            Text(
              warningText!,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: palette.expense,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Clean rounded progress bar.
class AnimatedProgressBar extends StatelessWidget {
  const AnimatedProgressBar({
    super.key,
    required this.value,
    required this.color,
    required this.backgroundColor,
    this.height = 8,
    this.palette,
  });

  final double value;
  final Color color;
  final Color backgroundColor;
  final double height;
  final AppPalette? palette;

  @override
  Widget build(BuildContext context) {
    final target = value.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: LinearProgressIndicator(
        value: target,
        minHeight: height,
        backgroundColor: backgroundColor,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

/// Clean GPU-cached background across the 4 themes.
class ThemedBackground extends StatelessWidget {
  const ThemedBackground({
    super.key,
    required this.palette,
    required this.child,
  });

  final AppPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = palette.isDark;
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: palette.background,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    );

    Gradient? gradient;
    if (palette.isSageMint) {
      gradient = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFE4EDE3), Color(0xFFD8E4D8), Color(0xFFD0DED0)],
      );
    } else if (palette.isVoltLime) {
      gradient = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF0E1707), Color(0xFF0A1105), Color(0xFF070C03)],
      );
    } else if (palette.isCute) {
      gradient = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFEFF6), Color(0xFFFFF6FA), Color(0xFFFFEEF5)],
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: gradient == null ? palette.background : null,
                  gradient: gradient,
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Clean, consistent card container with subtle fintech elevation.
class ThemedCard extends StatelessWidget {
  const ThemedCard({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.tint,
    this.onTap,
  });

  final AppPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? tint;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(palette.radius);
    Widget content = Padding(padding: padding, child: child);

    if (onTap != null) {
      content = InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: content,
      );
    }

    final Color borderColor = palette.isVoltLime
        ? palette.border
        : palette.isCute
            ? palette.border.withValues(alpha: 0.75)
            : palette.isLightClean
                ? palette.border.withValues(alpha: 0.85)
                : Colors.white.withValues(alpha: 0.9);

    final List<BoxShadow> shadows = palette.isVoltLime
        ? [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              offset: const Offset(0, 6),
              blurRadius: 14,
            ),
          ]
        : palette.isLightClean
            ? [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  offset: const Offset(0, 4),
                  blurRadius: 12,
                ),
              ]
            : [
                BoxShadow(
                  color: (palette.isCute
                          ? const Color(0xFFE84382)
                          : const Color(0xFF1A2E1E))
                      .withValues(alpha: 0.06),
                  offset: const Offset(0, 5),
                  blurRadius: 14,
                ),
              ];

    return Container(
      decoration: BoxDecoration(
        color: tint ?? palette.surface,
        borderRadius: radius,
        border: Border.all(color: borderColor, width: 1.1),
        boxShadow: shadows,
      ),
      child: Material(color: Colors.transparent, child: content),
    );
  }
}

class ThemedPillButton extends StatelessWidget {
  const ThemedPillButton({
    super.key,
    required this.palette,
    required this.label,
    required this.onPressed,
    this.icon,
    this.secondary = false,
  });

  final AppPalette palette;
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool secondary;

  @override
  Widget build(BuildContext context) {
    final bg = secondary ? palette.surfaceAlt : palette.accent;
    final fg = secondary ? palette.textPrimary : palette.onAccent;
    final radius = BorderRadius.circular(palette.isCute ? 99 : 15);

    return Material(
      color: onPressed == null ? bg.withValues(alpha: 0.45) : bg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: secondary
                ? Border.all(color: palette.border.withValues(alpha: 0.85))
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: fg),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Clean color-only selectable pill (NO checkmark icon).
class ColorSelectPill extends StatelessWidget {
  const ColorSelectPill({
    super.key,
    required this.palette,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.activeColor,
    this.compact = false,
  });

  final AppPalette palette;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Color? activeColor;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final tone = activeColor ?? palette.accent;
    final selectedFg = activeColor == null
        ? palette.onAccent
        : (tone.computeLuminance() > 0.55
            ? const Color(0xFF101611)
            : Colors.white);
    final radius = BorderRadius.circular(palette.isCute ? 99 : 13);

    return Material(
      color: selected ? tone : palette.surfaceAlt,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 11 : 14,
            vertical: compact ? 8 : 11,
          ),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected
                  ? tone
                  : palette.border.withValues(alpha: 0.75),
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: compact ? 14 : 16,
                  color: selected ? selectedFg : palette.textSecondary,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 12 : 13,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? selectedFg : palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData iconForWallet(String walletName) {
  final lower = walletName.toLowerCase();
  if (lower.contains('bank') ||
      lower.contains('bca') ||
      lower.contains('bri') ||
      lower.contains('bni') ||
      lower.contains('mandiri') ||
      lower.contains('rekening')) {
    return Icons.account_balance_rounded;
  }
  if (lower.contains('wallet') ||
      lower.contains('dana') ||
      lower.contains('gopay') ||
      lower.contains('ovo') ||
      lower.contains('shopee') ||
      lower.contains('qris')) {
    return Icons.smartphone_rounded;
  }
  if (lower.contains('gaji') || lower.contains('kerja')) {
    return Icons.work_outline_rounded;
  }
  if (lower.contains('saku') || lower.contains('jajan')) {
    return Icons.account_balance_wallet_outlined;
  }
  if (lower.contains('tunai') || lower.contains('cash')) {
    return Icons.payments_outlined;
  }
  return Icons.wallet_rounded;
}

IconData iconForCategory(String category, TxType type) {
  if (type == TxType.income) {
    switch (category) {
      case 'Uang Saku':
        return Icons.account_balance_wallet_rounded;
      case 'Gaji':
        return Icons.payments_rounded;
      case 'Freelance':
        return Icons.laptop_mac_rounded;
      case 'Bonus':
        return Icons.stars_rounded;
      case 'Hadiah':
        return Icons.card_giftcard_rounded;
      default:
        return Icons.south_west_rounded;
    }
  }
  switch (category) {
    case 'Makan & Minum':
      return Icons.restaurant_rounded;
    case 'Transport':
      return Icons.directions_bike_rounded;
    case 'Belanja':
      return Icons.shopping_bag_rounded;
    case 'Tagihan':
      return Icons.receipt_long_rounded;
    case 'Kuliah':
      return Icons.school_rounded;
    case 'Hiburan':
      return Icons.movie_rounded;
    case 'Kesehatan':
      return Icons.medical_services_rounded;
    default:
      return Icons.north_east_rounded;
  }
}
