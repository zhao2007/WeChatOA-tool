import 'package:flutter/material.dart';

class SheetAction<T> {
  const SheetAction({
    required this.value,
    required this.label,
    required this.icon,
    this.destructive = false,
    this.enabled = true,
  });

  final T value;
  final String label;
  final IconData icon;
  final bool destructive;
  final bool enabled;
}

/// 底部动作面板，返回被点中的 value。
Future<T?> showActionSheet<T>(
  BuildContext context, {
  required List<SheetAction<T>> actions,
  String? title,
  String? subtitle,
}) {
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (title != null)
                Padding(
                  padding:
                      EdgeInsets.fromLTRB(6, 0, 6, subtitle == null ? 14 : 4),
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              if (subtitle != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
                  child: Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ...actions.map((action) {
                final color =
                    action.destructive ? scheme.error : scheme.onSurface;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color:
                        scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: action.enabled
                          ? () => Navigator.of(sheetContext).pop(action.value)
                          : null,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 15),
                        child: Row(
                          children: [
                            Icon(
                              action.icon,
                              size: 20,
                              color: action.enabled
                                  ? color
                                  : scheme.onSurfaceVariant
                                      .withValues(alpha: 0.4),
                            ),
                            const SizedBox(width: 14),
                            Text(
                              action.label,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                color: action.enabled
                                    ? color
                                    : scheme.onSurfaceVariant
                                        .withValues(alpha: 0.4),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 2),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                child: const Text('取消'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
