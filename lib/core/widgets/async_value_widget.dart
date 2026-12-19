import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'package:numriddle/core/widgets/error_view.dart';

class AsyncValueWidget<T> extends StatelessWidget {
  const AsyncValueWidget({
    required this.value,
    required this.data,
    this.loading,
    this.error,
    super.key,
  });

  final AsyncValue<T> value;
  final Widget Function(T) data;
  final Widget? loading;
  final Widget Function(Object, StackTrace)? error;

  @override
  Widget build(BuildContext context) => value.when(
    data: data,
    loading: () => loading ?? const Center(child: CircularProgressIndicator()),
    error: (e, st) => (error ?? (e, _) => ErrorView(message: '$e'))(e, st),
  );
}
