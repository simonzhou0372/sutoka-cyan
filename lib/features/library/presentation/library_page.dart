import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/navigation/app_shell.dart';
import '../../../shared/providers/app_providers.dart' as app_providers;
import '../../../shared/widgets/glass_panel.dart';
import '../../../shared/widgets/network_image_with_headers.dart';
import '../state/local_favorites_controller.dart';

class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final Set<String> _selectedSources = {};
  bool _selectAll = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    Future.microtask(() {
      ref.read(app_providers.libraryProvider.notifier).loadFavorites();
      final sources = ref.read(app_providers.sourceConfigsProvider);
      _selectedSources.addAll(sources.map((s) => s.id));
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final localFavorites = ref.watch(app_providers.localFavoritesProvider);

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => appShellScaffoldKey.currentState?.openDrawer(),
          ),
        ),
        title: const Text('收藏'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterDialog(context),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            TabBar(
              controller: _tabController,
              tabs: [
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.bookmark_rounded, size: 18),
                      const SizedBox(width: 6),
                      Text('本地收藏 (${localFavorites.items.length})'),
                    ],
                  ),
                ),
                const Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.cloud_rounded, size: 18),
                      SizedBox(width: 6),
                      Text('云收藏'),
                    ],
                  ),
                ),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildLocalFavorites(),
                  _buildCloudFavorites(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocalFavorites() {
    final localFavorites = ref.watch(app_providers.localFavoritesProvider);

    if (localFavorites.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (localFavorites.items.isEmpty) {
      return Center(
        child: GlassPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.bookmark_border_rounded, size: 64, color: Colors.grey[400]),
              const SizedBox(height: 16),
              Text('本地收藏为空', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(
                '在详情页点击收藏按钮可添加本地收藏',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
      itemCount: localFavorites.items.length,
      itemBuilder: (context, index) {
        final item = localFavorites.items[index];
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _LocalFavoriteCard(
            item: item,
            onTap: () => _openMediaDetail(context, item.listing, item.sourceId, item.sourceName),
            onRemove: () {
              ref.read(app_providers.localFavoritesProvider.notifier).removeFavorite(
                    listingId: item.listing.id,
                    sourceId: item.sourceId,
                  );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('已取消本地收藏')),
              );
            },
          ),
        );
      },
    );
  }

  void _showFilterDialog(BuildContext context) {
    final sources = ref.read(app_providers.sourceConfigsProvider);
    showModalBottomSheet(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('筛选站点', style: Theme.of(context).textTheme.titleLarge),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            _selectAll = true;
                            _selectedSources.clear();
                            _selectedSources.addAll(sources.map((s) => s.id));
                          });
                          },
                          child: const Text('全选'),
                        ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            _selectAll = false;
                            _selectedSources.clear();
                          });
                        },
                        child: const Text('全清'),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: sources.map((source) {
                  final isSelected = _selectAll || _selectedSources.contains(source.id);
                  return FilterChip(
                    label: Text(source.name),
                    selected: isSelected,
                    onSelected: (selected) {
                      setSheetState(() {
                        if (selected) {
                          _selectedSources.add(source.id);
                        } else {
                          _selectedSources.remove(source.id);
                          _selectAll = false;
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCloudFavorites() {
    final libraryState = ref.watch(app_providers.libraryProvider);
    final sources = ref.watch(app_providers.sourceConfigsProvider);

    final sourcesWithFavorites = sources.where((s) => s.favorites != null).toList();

    if (libraryState.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 获取当前选中的源站
    SourceConfig? selectedSource;
    for (final s in sourcesWithFavorites) {
      if (s.id == libraryState.selectedSourceId) {
        selectedSource = s;
        break;
      }
    }
    final categories = selectedSource?.favorites?.categories;
    final hasError = libraryState.error != null;
    final favorites = libraryState.selectedFavorites;

    // 构造始终显示的选择栏
    Widget buildSelectorBar() {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            if (sourcesWithFavorites.isNotEmpty)
              Expanded(
                child: PopupMenuButton<String>(
                  child: Chip(
                    avatar: const Icon(Icons.source_rounded, size: 16),
                    label: Text(selectedSource?.name ?? '选择源站'),
                  ),
                  onSelected: (sourceId) {
                    ref.read(app_providers.libraryProvider.notifier).selectSource(sourceId);
                  },
                  itemBuilder: (context) {
                    return sourcesWithFavorites.map((source) {
                      return PopupMenuItem<String>(
                        value: source.id,
                        child: Row(
                          children: [
                            if (libraryState.selectedSourceId == source.id)
                              const Icon(Icons.check, size: 18),
                            const SizedBox(width: 8),
                            Text(source.name),
                          ],
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
            if (categories != null && categories.isNotEmpty) ...[
              const SizedBox(width: 8),
              Expanded(
                child: PopupMenuButton<String>(
                  child: Chip(
                    avatar: const Icon(Icons.folder_outlined, size: 16),
                    label: Text(libraryState.selectedCategory != null
                        ? categories.firstWhere((c) => c.id == libraryState.selectedCategory,
                            orElse: () => categories.first).label
                        : '选择分类'),
                  ),
                  onSelected: (categoryId) {
                    ref.read(app_providers.libraryProvider.notifier).selectCategory(
                          selectedSource!.id,
                          categoryId,
                        );
                  },
                  itemBuilder: (context) {
                    return (categories as List<dynamic>).map((cat) {
                      final category = cat as SourceFavoriteCategory;
                      return PopupMenuItem<String>(
                        value: category.id,
                        child: Row(
                          children: [
                            if (libraryState.selectedCategory == category.id)
                              const Icon(Icons.check, size: 18),
                            const SizedBox(width: 8),
                            Text(category.label),
                          ],
                        ),
                      );
                    }).toList();
                  },
                ),
              ),
            ],
            IconButton(
              onPressed: () => ref.read(app_providers.libraryProvider.notifier).refreshFavorites(),
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
      );
    }

    if (sourcesWithFavorites.isEmpty) {
      return Column(
        children: [
          buildSelectorBar(),
          Expanded(
            child: Center(
              child: GlassPanel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmark_border_rounded, size: 64, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text('没有已登录的源站支持收藏功能', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text('请先在设置中登录源站', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (hasError) {
      return Column(
        children: [
          buildSelectorBar(),
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: GlassPanel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.error_outline_rounded, size: 48, color: Theme.of(context).colorScheme.error),
                      const SizedBox(height: 16),
                      Text('加载失败', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 8),
                      Text(
                        libraryState.error!,
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: () => ref.read(app_providers.libraryProvider.notifier).loadFavorites(),
                        child: const Text('重试'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    if (favorites.isEmpty) {
      return Column(
        children: [
          buildSelectorBar(),
          Expanded(
            child: Center(
              child: GlassPanel(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bookmark_border_rounded, size: 64, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text('该源站收藏为空', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    Text('去发现页搜索添加一些吧', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        buildSelectorBar(),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
            itemCount: favorites.length,
            itemBuilder: (context, index) {
              final item = favorites[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _CloudFavoriteCard(
                  item: item,
                  sourceId: libraryState.selectedSourceId!,
                  onTap: () => _openMediaDetail(context, item, libraryState.selectedSourceId!),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  
  void _openMediaDetail(BuildContext context, SourceMediaListing item, String sourceId, [String? sourceName]) {
    final sources = ref.read(app_providers.sourceConfigsProvider);
    final source = sources.firstWhere((s) => s.id == sourceId);

    context.push('/media', extra: SourceMediaRoutePayload(
      sourceId: sourceId,
      sourceName: sourceName ?? source.name,
      listing: item,
    ));
  }
}

class _LocalFavoriteCard extends StatelessWidget {
  const _LocalFavoriteCard({
    required this.item,
    required this.onTap,
    required this.onRemove,
  });

  final LocalFavoriteItem item;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 80,
                height: 110,
                child: item.listing.coverUrl.isEmpty
                    ? Container(
                        color: const Color(0xFFE4ECFF),
                        alignment: Alignment.center,
                        child: const Icon(Icons.image_rounded),
                      )
                    : NetworkImageWithHeaders(
                        url: item.listing.coverUrl,
                        headers: null,
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.listing.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (item.listing.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.listing.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.black.withValues(alpha: 0.65)),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    item.sourceName,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.bookmark_remove_rounded),
              tooltip: '取消收藏',
            ),
          ],
        ),
      ),
    );
  }
}

class _CloudFavoriteCard extends ConsumerWidget {
  const _CloudFavoriteCard({
    required this.item,
    required this.sourceId,
    required this.onTap,
  });

  final SourceMediaListing item;
  final String sourceId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cookie = ref.watch(app_providers.sourceCookiesProvider)[sourceId];
    final sources = ref.watch(app_providers.sourceConfigsProvider);
    final source = sources.firstWhere((s) => s.id == sourceId);
    final imageHeaders = cookie != null && cookie.isNotEmpty
        ? {...source.headers, 'Cookie': cookie}
        : source.headers;

    return GlassPanel(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(28),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 80,
                height: 110,
                child: item.coverUrl.isEmpty
                    ? Container(
                        color: const Color(0xFFE4ECFF),
                        alignment: Alignment.center,
                        child: const Icon(Icons.image_rounded),
                      )
                    : NetworkImageWithHeaders(
                        url: item.coverUrl,
                        headers: imageHeaders,
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  if (item.subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Colors.black.withValues(alpha: 0.65)),
                    ),
                  ],
                  if (item.tags.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: item.tags.take(3).map((tag) {
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            color: Colors.white.withValues(alpha: 0.62),
                          ),
                          child: Text(tag, style: const TextStyle(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                    ),
                  ],
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded),
          ],
        ),
      ),
    );
  }
}
