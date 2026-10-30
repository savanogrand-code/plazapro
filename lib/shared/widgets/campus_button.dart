import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/campus_colors.dart';
import '../../core/theme/campus_typography.dart';
import '../../core/theme/campus_shadows.dart';
import '../../core/theme/campus_spacing.dart';

/// Button variant
enum CampusButtonVariant { primary, secondary, ghost, destructive }

/// Campus UI — Primary Button Component
///
/// Usage:
/// ```dart
/// CampusButton(label: 'Sign in', onTap: () {});
/// CampusButton.secondary(label: 'Cancel', onTap: () {});
/// ```
class CampusButton extends StatelessWidget {
  const CampusButton({
    super.key,
    required this.label,
    required this.onTap,
    this.variant = CampusButtonVariant.primary,
    this.icon,
    this.isLoading = false,
    this.isDisabled = false,
    this.expand = true,
  });

  const CampusButton.secondary({
    Key? key,
    required String label,
    required VoidCallback? onTap,
    Widget? icon,
    bool isLoading = false,
    bool isDisabled = false,
    bool expand = true,
  }) : this(
          key: key,
          label: label,
          onTap: onTap,
          variant: CampusButtonVariant.secondary,
          icon: icon,
          isLoading: isLoading,
          isDisabled: isDisabled,
          expand: expand,
        );

  const CampusButton.ghost({
    Key? key,
    required String label,
    required VoidCallback? onTap,
    Widget? icon,
    bool isLoading = false,
    bool isDisabled = false,
    bool expand = false,
  }) : this(
          key: key,
          label: label,
          onTap: onTap,
          variant: CampusButtonVariant.ghost,
          icon: icon,
          isLoading: isLoading,
          isDisabled: isDisabled,
          expand: expand,
        );

  const CampusButton.destructive({
    Key? key,
    required String label,
    required VoidCallback? onTap,
    Widget? icon,
    bool isLoading = false,
    bool isDisabled = false,
    bool expand = true,
  }) : this(
          key: key,
          label: label,
          onTap: onTap,
          variant: CampusButtonVariant.destructive,
          icon: icon,
          isLoading: isLoading,
          isDisabled: isDisabled,
          expand: expand,
        );

  final String label;
  final VoidCallback? onTap;
  final CampusButtonVariant variant;
  final Widget? icon;
  final bool isLoading;
  final bool isDisabled;

  /// Whether the button expands to fill available width
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isActive = !isDisabled && !isLoading && onTap != null;

    Widget button = _CampusButtonBase(
      variant: variant,
      isDark: isDark,
      isActive: isActive,
      isLoading: isLoading,
      icon: icon,
      label: label,
      onTap: isActive
          ? () {
              HapticFeedback.lightImpact();
              onTap?.call();
            }
          : null,
    );

    if (expand) {
      return SizedBox(width: double.infinity, child: button);
    }
    return button;
  }
}

class _CampusButtonBase extends StatelessWidget {
  const _CampusButtonBase({
    required this.variant,
    required this.isDark,
    required this.isActive,
    required this.isLoading,
    required this.label,
    this.icon,
    this.onTap,
  });

  final CampusButtonVariant variant;
  final bool isDark;
  final bool isActive;
  final bool isLoading;
  final String label;
  final Widget? icon;
  final VoidCallback? onTap;

  Color get _bg {
    if (!isActive) return isDark ? CampusColors.surfaceVariantDark : CampusColors.surfaceVariant;
    return switch (variant) {
      CampusButtonVariant.primary => isDark ? CampusColors.amberLight : CampusColors.amber,
      CampusButtonVariant.secondary => Colors.transparent,
      CampusButtonVariant.ghost => Colors.transparent,
      CampusButtonVariant.destructive => CampusColors.error,
    };
  }

  Color get _fg {
    if (!isActive) return isDark ? CampusColors.textTertiaryDark : CampusColors.textTertiary;
    return switch (variant) {
      CampusButtonVariant.primary => isDark ? const Color(0xFF1A1512) : CampusColors.onAmber,
      CampusButtonVariant.secondary => isDark ? CampusColors.amberLight : CampusColors.amber,
      CampusButtonVariant.ghost => isDark ? CampusColors.amberLight : CampusColors.amber,
      CampusButtonVariant.destructive => Colors.white,
    };
  }

  BorderSide get _border => switch (variant) {
        CampusButtonVariant.secondary => BorderSide(
            color: isActive
                ? (isDark ? CampusColors.amberLight : CampusColors.amber)
                : (isDark ? CampusColors.borderDark : CampusColors.border),
            width: 1.5,
          ),
        _ => BorderSide.none,
      };

  List<BoxShadow> get _shadow =>
      (variant == CampusButtonVariant.primary && isActive)
          ? CampusShadows.amberButton
          : CampusShadows.none;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _bg,
        borderRadius: BorderRadius.circular(CampusRadius.md),
        border: Border.fromBorderSide(_border),
        boxShadow: _shadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(CampusRadius.md),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(CampusRadius.md),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 15),
            child: isLoading
                ? Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(_fg),
                      ),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (icon != null) ...[
                        IconTheme(
                          data: IconThemeData(color: _fg, size: 18),
                          child: icon!,
                        ),
                        const SizedBox(width: 8),
                      ],
                      Text(label, style: CampusTextStyles.buttonLG(color: _fg)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
