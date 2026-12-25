// Flutter imports:
import 'package:flutter/material.dart';

/// Unified Material 3 Expressive (MD3E) pill search bar used across Home,
/// Search, Search Results, and Download History so all search inputs share
/// identical shape, elevation-free tonal surface, typography, and E-Ink styling.
class Md3eSearchBar extends StatelessWidget {
  const Md3eSearchBar({
    super.key,
    required this.hintText,
    required this.einkMode,
    this.controller,
    this.autofocus = false,
    this.readOnlyTap = false,
    this.onTap,
    this.onChanged,
    this.onSubmitted,
    this.leading,
    this.trailing,
    this.height = 48,
    this.textFieldKey,
    this.tapKey,
  });

  final String hintText;
  final bool einkMode;
  final TextEditingController? controller;
  final bool autofocus;
  final bool readOnlyTap;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? leading;
  final Widget? trailing;
  final double height;
  final Key? textFieldKey;
  final Key? tapKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final fillColor = einkMode ? Colors.white : scheme.surfaceContainerHigh;
    final borderSide = einkMode
        ? const BorderSide(color: Colors.black, width: 1.5)
        : BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.45));
    final shape = einkMode
        ? RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
            side: borderSide,
          )
        : StadiumBorder(side: borderSide);
    final iconColor = einkMode ? Colors.black : scheme.onSurfaceVariant;
    final textStyle = theme.textTheme.bodyLarge?.copyWith(
      color: einkMode ? Colors.black : scheme.onSurface,
      fontSize: 15,
    );
    final hintStyle = theme.textTheme.bodyLarge?.copyWith(
      color: einkMode ? Colors.black87 : scheme.onSurfaceVariant,
      fontSize: 15,
    );

    if (readOnlyTap) {
      return Material(
        color: fillColor,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: tapKey,
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  leading ?? Icon(Icons.search_rounded, size: 22, color: iconColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      hintText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: hintStyle,
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: fillColor,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            const SizedBox(width: 14),
            leading ?? Icon(Icons.search_rounded, size: 20, color: iconColor),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: textFieldKey,
                controller: controller,
                autofocus: autofocus,
                showCursor: true,
                cursorColor: einkMode ? Colors.black : scheme.primary,
                textInputAction: TextInputAction.search,
                style: textStyle,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                decoration: InputDecoration(
                  hintText: hintText,
                  hintStyle: hintStyle,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            if (trailing != null) trailing! else const SizedBox(width: 12),
          ],
        ),
      ),
    );
  }
}
