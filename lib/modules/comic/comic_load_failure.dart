import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/comic/comic_source.dart';
import '../../core/sources/source_preferences.dart';
import '../../core/widgets/empty_state.dart';
import '../../core/widgets/load_failure.dart';
import 'comic_account_dialog.dart';
import 'comic_providers.dart';

class ComicLoadFailure extends ConsumerWidget {
  const ComicLoadFailure({
    super.key,
    required this.source,
    required this.error,
    required this.onRetry,
    this.fallbackMessage = '加载失败',
  });

  final ComicSource? source;
  final Object? error;
  final VoidCallback onRetry;
  final String fallbackMessage;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reason = error;
    final kind = reason == null ? null : classifySourceFailure(reason);
    final source = this.source;
    if (source != null && (source.hasLogin || source.hasCookieLogin)) {
      final logged = ref.watch(comicLoginProvider(source.key)).valueOrNull;
      final expired =
          kind == SourceFailureKind.authentication && logged == true;
      if (kind == SourceFailureKind.authentication ||
          (source.requireLogin &&
              logged == false &&
              (kind == null || kind == SourceFailureKind.unknown))) {
        return EmptyState(
          icon: Icons.lock_outline_rounded,
          message: expired ? '登录已过期，请重新登录' : '该源需要登录',
          actionLabel: expired ? '重新登录' : '去登录',
          onAction: () async {
            final recovered = await showDialog<bool>(
              context: context,
              builder: (_) =>
                  ComicAccountDialog(source: source, recoverSession: true),
            );
            if (recovered != true || !context.mounted) return;
            ref.invalidate(comicLoginProvider(source.key));
            onRetry();
          },
        );
      }
    }
    return LoadFailure(
      error: reason ?? StateError(fallbackMessage),
      fallbackMessage: fallbackMessage,
      onRetry: onRetry,
    );
  }
}
