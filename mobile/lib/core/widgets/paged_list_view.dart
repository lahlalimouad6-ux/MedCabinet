import 'package:material_ui/material_ui.dart';

import '../network/page_result.dart';
import 'states.dart';

/// Liste paginée côté serveur avec chargement progressif, tirer-pour-rafraîchir,
/// états de chargement, d'erreur et de liste vide.
///
/// Changer [reloadKey] (ex. un filtre de recherche) recharge la liste depuis la page 0.
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    this.reloadKey,
    this.emptyMessage = 'Aucun élément.',
    this.emptyIcon = Icons.inbox_outlined,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 96),
    this.header,
  });

  final Future<PageResult<T>> Function(int page) fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Object? reloadKey;
  final String emptyMessage;
  final IconData emptyIcon;
  final EdgeInsets padding;
  final Widget? header;

  @override
  State<PagedListView<T>> createState() => _PagedListViewState<T>();
}

class _PagedListViewState<T> extends State<PagedListView<T>> {
  final _items = <T>[];
  final _scroll = ScrollController();
  int _nextPage = 0;
  bool _loading = false;
  bool _isLast = false;
  Object? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant PagedListView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reloadKey != widget.reloadKey) _load(reset: true);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) _load();
  }

  Future<void> _load({bool reset = false}) async {
    if (reset) {
      _generation++;
      _nextPage = 0;
      _isLast = false;
      _error = null;
      _items.clear();
      _loading = false;
    }
    if (_loading || _isLast) return;
    final generation = _generation;
    setState(() => _loading = true);
    try {
      final page = await widget.fetch(_nextPage);
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.content);
        _isLast = page.isLast || page.content.isEmpty;
        _nextPage++;
        _error = null;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() => _error = e);
    } finally {
      if (mounted && generation == _generation) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      if (_error != null) return ErrorView(error: _error!, onRetry: () => _load(reset: true));
      if (_loading) return const LoadingView();
    }
    return RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView.separated(
        controller: _scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: widget.padding,
        itemCount: _items.length + 2,
        separatorBuilder: (_, index) => SizedBox(height: index == 0 ? 0 : 10),
        itemBuilder: (context, index) {
          if (index == 0) return widget.header ?? const SizedBox.shrink();
          if (index == _items.length + 1) {
            if (_items.isEmpty) {
              return SizedBox(height: 320, child: EmptyView(message: widget.emptyMessage, icon: widget.emptyIcon));
            }
            if (_error != null) {
              return TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Réessayer'));
            }
            return _isLast
                ? const SizedBox(height: 8)
                : const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
          }
          return widget.itemBuilder(context, _items[index - 1]);
        },
      ),
    );
  }
}
