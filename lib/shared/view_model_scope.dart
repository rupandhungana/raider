import 'package:flutter/widgets.dart';

import 'app_scope.dart';

/// Creates a view model once, rebuilds [builder] whenever it changes, and
/// disposes it when the screen goes away.
class ViewModelScope<T extends ChangeNotifier> extends StatefulWidget {
  const ViewModelScope({super.key, required this.create, required this.builder});

  final T Function(AppScope scope) create;
  final Widget Function(BuildContext context, T viewModel) builder;

  @override
  State<ViewModelScope<T>> createState() => _ViewModelScopeState<T>();
}

class _ViewModelScopeState<T extends ChangeNotifier> extends State<ViewModelScope<T>> {
  T? _viewModel;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _viewModel ??= widget.create(AppScope.of(context));
  }

  @override
  void dispose() {
    _viewModel?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = _viewModel!;
    return ListenableBuilder(listenable: viewModel, builder: (context, _) => widget.builder(context, viewModel));
  }
}
