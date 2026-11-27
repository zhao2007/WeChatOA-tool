import 'package:flutter/material.dart';

import '../../core/error/app_failure.dart';

/// 轻提示：带图标，失败态用错误色。
void showToast(
  BuildContext context,
  String message, {
  IconData? icon,
  bool isError = false,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;

  final scheme = Theme.of(context).colorScheme;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: Duration(milliseconds: isError ? 3600 : 2000),
        content: Row(
          children: [
            Icon(
              icon ??
                  (isError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded),
              size: 18,
              color: isError ? scheme.errorContainer : Colors.white70,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
}

/// 把异常转成用户能看懂的一句话。
void showFailureToast(BuildContext context, Object error) {
  final failure = toAppFailure(error);
  showToast(
    context,
    failure.hint == null
        ? failure.message
        : '${failure.message}\n${failure.hint}',
    icon: switch (failure.kind) {
      FailureKind.invalidLink => Icons.link_off_rounded,
      FailureKind.deleted => Icons.delete_outline_rounded,
      FailureKind.blocked => Icons.shield_outlined,
      FailureKind.network => Icons.wifi_off_rounded,
      _ => Icons.error_outline_rounded,
    },
    isError: true,
  );
}
