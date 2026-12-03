import 'package:flutter/material.dart';

import '../sources/source_preferences.dart';
import 'empty_state.dart';

class LoadFailure extends StatelessWidget {
  const LoadFailure({
    super.key,
    required this.error,
    required this.onRetry,
    this.fallbackMessage = '加载失败',
  });

  final Object error;
  final VoidCallback onRetry;
  final String fallbackMessage;

  @override
  Widget build(BuildContext context) {
    final kind = classifySourceFailure(error);
    final message = switch (kind) {
      SourceFailureKind.authentication => '源站要求重新验证登录，请检查账号状态',
      SourceFailureKind.restricted => '源站拒绝了本次访问，可以稍后重试',
      SourceFailureKind.timeout => '源站请求已超时，可以重试',
      SourceFailureKind.network => '无法连接源站，请检查网络后重试',
      SourceFailureKind.unavailable => '源站暂时无法提供内容，请稍后重试',
      SourceFailureKind.parsing => '源站返回的内容无法读取，请稍后重试',
      SourceFailureKind.unknown => fallbackMessage,
    };
    return EmptyState(
      icon: Icons.cloud_off_rounded,
      message: message,
      actionLabel: '重试',
      onAction: onRetry,
    );
  }
}
