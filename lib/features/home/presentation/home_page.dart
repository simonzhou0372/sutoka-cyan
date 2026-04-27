import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/navigation/app_shell.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/glass_panel.dart';
import '../../../shared/widgets/source_media_card.dart';
import '../state/home_controller.dart';
import 'search_page.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    // Initialize with first source
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sources = ref.read(sourceConfigsProvider);
      if (sources.isNotEmpty) {
        ref.read(homeControllerProvider.notifier).selectSource(sources.first.id);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (maxScroll > 0 && currentScroll >= maxScroll - 200) {
      ref.read(homeControllerProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(sourceConfigsProvider);
    final homeState = ref.watch(homeControllerProvider);
    final cookies = ref.watch(sourceCookiesProvider);

    if (sources.isEmpty) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: GlassPanel(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('当前还没有源站配置。'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => ref
                        .read(sourceRegistryProvider.notifier)
                        .importBundledSources(),
                    child: const Text('导入内置源'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final currentSource = _currentSource(sources, homeState.selectedSourceId);
    final sections = currentSource?.search.sections ?? [];

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => appShellScaffoldKey.currentState?.openDrawer(),
          ),
        ),
        title: Text(currentSource?.name ?? '首页'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push('/search'),
            tooltip: '搜索',
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Source tabs
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: sources.length,
                itemBuilder: (context, index) {
                  final source = sources[index];
                  final isSelected = source.id == homeState.selectedSourceId;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _SourceTab(
                      source: source,
                      isSelected: isSelected,
                      hasCookie: cookies[source.id]?.isNotEmpty == true,
                      onTap: () => ref
                          .read(homeControllerProvider.notifier)
                          .selectSource(source.id),
                    ),
                  );
                },
              ),
            ),
            // Section sub-tabs (only show if source has sections)
            if (sections.isNotEmpty)
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: sections.length,
                  itemBuilder: (context, index) {
                    final section = sections[index];
                    final isSelected = section.id == homeState.selectedSectionId;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _SectionTab(
                        section: section,
                        isSelected: isSelected,
                        onTap: () => ref
                            .read(homeControllerProvider.notifier)
                            .selectSection(section.id),
                      ),
                    );
                  },
                ),
              ),
            // Sort dropdown (only show if current section has sort options)
            if (sections.isNotEmpty)
              _buildSortDropdown(homeState, sections),
            // Content
            Expanded(
              child: _buildContent(context, ref, homeState, currentSource, cookies),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSortDropdown(HomeState homeState, List<SourceSection> sections) {
    final currentSection = sections.firstWhere(
      (s) => s.id == homeState.selectedSectionId,
      orElse: () => sections.first,
    );
    if (currentSection.sortOptions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Text(
            '排序:',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            initialValue: homeState.selectedSortId,
            onSelected: (sortId) => ref
                .read(homeControllerProvider.notifier)
                .selectSort(sortId),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _currentSortLabel(currentSection, homeState.selectedSortId),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const Icon(Icons.arrow_drop_down, size: 20),
                ],
              ),
            ),
            itemBuilder: (context) => currentSection.sortOptions
                .map(
                  (sort) => PopupMenuItem(
                    value: sort.id,
                    child: Text(sort.label),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  String _currentSortLabel(SourceSection section, String? sortId) {
    if (sortId == null) return '默认';
    final sort = section.sortOptions.where((s) => s.id == sortId).firstOrNull;
    return sort?.label ?? '默认';
  }

  Widget _buildContent(
    BuildContext context,
    WidgetRef ref,
    HomeState homeState,
    SourceConfig? currentSource,
    Map<String, String?> cookies,
  ) {
    if (homeState.isLoading && homeState.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (homeState.error != null && homeState.items.isEmpty) {
      return Center(
        child: GlassPanel(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: 12),
              Text(homeState.error!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.read(homeControllerProvider.notifier).selectSource(
                      homeState.selectedSourceId ?? currentSource?.id ?? '',
                    ),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    if (homeState.items.isEmpty) {
      return Center(
        child: GlassPanel(
          child: Text(
            currentSource == null
                ? '请先选择源站'
                : '该板块暂时没有内容',
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ),
      );
    }

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
      children: [
        ...homeState.items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SourceMediaCard(
              item: item,
              sourceId: currentSource?.id ?? '',
              sourceName: currentSource?.name ?? '',
              imageHeaders: _imageHeaders(
                currentSource?.headers ?? const {},
                cookies[currentSource?.id ?? ''],
              ),
              onTagTap: (tag) {
                ref.read(searchTagProvider.notifier).clearSelectedTags();
                ref.read(searchTagProvider.notifier).addManualTag(tag);
                if (context.mounted) {
                  context.go('/search');
                }
              },
            ),
          ),
        ),
        if (homeState.isLoading)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  SourceConfig? _currentSource(List<SourceConfig> sources, String? sourceId) {
    if (sourceId == null) return sources.isEmpty ? null : sources.first;
    for (final source in sources) {
      if (source.id == sourceId) return source;
    }
    return sources.isEmpty ? null : sources.first;
  }

  Map<String, String>? _imageHeaders(
    Map<String, String> sourceHeaders,
    String? cookie,
  ) {
    if (sourceHeaders.isEmpty && (cookie == null || cookie.isEmpty)) {
      return null;
    }
    return {
      ...sourceHeaders,
      if (cookie != null && cookie.trim().isNotEmpty) 'Cookie': cookie.trim(),
    };
  }
}

class _SourceTab extends StatelessWidget {
  const _SourceTab({
    required this.source,
    required this.isSelected,
    required this.hasCookie,
    required this.onTap,
  });

  final SourceConfig source;
  final bool isSelected;
  final bool hasCookie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isSelected
              ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.45),
          border: Border.all(
            color: isSelected
                ? Theme.of(context).colorScheme.primary
                : Colors.white.withValues(alpha: 0.55),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              source.name,
              style: TextStyle(
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : null,
                fontWeight: isSelected ? FontWeight.w600 : null,
              ),
            ),
            if (hasCookie) ...[
              const SizedBox(width: 6),
              Icon(
                Icons.cookie,
                size: 16,
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Colors.white60,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SectionTab extends StatelessWidget {
  const _SectionTab({
    required this.section,
    required this.isSelected,
    required this.onTap,
  });

  final SourceSection section;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final secondaryColor = Theme.of(context).colorScheme.secondary;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: isSelected
              ? secondaryColor.withValues(alpha: 0.25)
              : Colors.black.withValues(alpha: 0.3),
          border: Border.all(
            color: isSelected ? secondaryColor : Colors.white.withValues(alpha: 0.3),
          ),
        ),
        child: Text(
          section.label,
          style: TextStyle(
            fontSize: 13,
            color: isSelected ? secondaryColor : Colors.white,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}