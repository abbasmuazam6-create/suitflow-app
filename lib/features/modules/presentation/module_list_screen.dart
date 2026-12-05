import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/app_colors.dart';
import '../../../app/theme/app_spacing.dart';
import '../../../core/data/resource_repository.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/pull_to_refresh.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/module_config.dart';
import '../domain/module_strings.dart';
import 'module_detail_screen.dart';
import 'module_form_screen.dart';

/// A searchable, paged list for any module, with an add button when the
/// person may create records.
class ModuleListScreen extends ConsumerStatefulWidget {
  const ModuleListScreen({super.key, required this.module});

  final ModuleConfig module;

  @override
  ConsumerState<ModuleListScreen> createState() => _ModuleListScreenState();
}

class _ModuleListScreenState extends ConsumerState<ModuleListScreen> {
  final List<Map<String, dynamic>> _items = [];
  int _page = 1;
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _error;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false, bool silent = false}) async {
    setState(() {
      if (more) {
        _loadingMore = true;
      } else if (!silent) {
        _loading = true;
        _error = null;
      }
    });
    final page = more ? _page + 1 : 1;
    try {
      final result = await ref.read(resourceRepositoryProvider).list(
            widget.module.path,
            query: {if (_query.isNotEmpty) 'q': _query},
            page: page,
          );
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(result.items);
        _page = result.currentPage;
        _hasMore = result.hasMore;
        _loading = false;
        _loadingMore = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  Future<void> _open(Widget screen) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final user = ref.watch(authControllerProvider).value;
    final module = widget.module;
    final colors = context.domainColors;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.moduleTitle(module.id)),
        actions: [
          RefreshButton(
            tooltip: strings.word('refresh'),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButton: user != null && module.mayCreate(user)
          ? FloatingActionButton.extended(
              key: const Key('module-add'),
              icon: const Icon(Icons.add),
              label: Text(strings.word('add')),
              onPressed: () => _open(
                ModuleFormScreen(
                  title: strings.moduleTitle(module.id),
                  fields: module.fields,
                  autoUuid: module.autoUuid,
                  submit: (repo, body) =>
                      repo.send('POST', module.path, body).then((_) {}),
                ),
              ),
            )
          : null,
      body: SafeArea(
        child: Align(
          alignment: AlignmentDirectional.topCenter,
          child: ConstrainedBox(
            constraints:
                const BoxConstraints(maxWidth: AppSizes.contentMaxWidth),
            child: Column(
              children: [
                if (module.searchable)
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: TextField(
                      key: const Key('module-search'),
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        labelText: strings.word('search'),
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onSubmitted: (text) {
                        _query = text.trim();
                        _load();
                      },
                    ),
                  ),
                Expanded(child: _body(strings, colors)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _body(AppStrings strings, DomainColors colors) {
    if (_loading) return const LoadingView();
    if (_error != null) {
      return PullToRefresh(
        onRefresh: () => _load(silent: true),
        child: ErrorView(
          message: _error!,
          retryLabel: strings.retry,
          onRetry: _load,
        ),
      );
    }
    if (_items.isEmpty) {
      return PullToRefresh(
        onRefresh: () => _load(silent: true),
        child: EmptyView(message: strings.word('no_records')),
      );
    }

    final module = widget.module;
    return RefreshIndicator(
      onRefresh: () => _load(silent: true),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: _items.length + (_hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          if (index == _items.length) {
            return TextButton(
              key: const Key('module-more'),
              onPressed: _loadingMore ? null : () => _load(more: true),
              child: Text(strings.word('load_more')),
            );
          }
          final item = _items[index];
          return AppListTile(
            key: Key('row-${item['id']}'),
            icon: module.icon,
            color: colors.of(module.area),
            title: module.title(item, strings),
            subtitle: module.subtitle(item, strings),
            onTap: module.hasDetail
                ? () => _open(ModuleDetailScreen(module: module, item: item))
                : null,
          );
        },
      ),
    );
  }
}
