import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/navigation/app_shell.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/glass_panel.dart';
import '../../../shared/widgets/source_media_card.dart';

final exploreProvider = StateNotifierProvider<ExploreController, ExploreState>(
  (ref) => ExploreController(ref),
);

class ExploreState {
  final List<SourceMediaListing> items;
  final bool isLoading;
  final String? error;

  ExploreState({
    this.items = const [],
    this.isLoading = false,
    this.error,
  });

  ExploreState copyWith({
    List<SourceMediaListing>? items,
    bool? isLoading,
    String? error,
  }) {
    return ExploreState(
      items: items ?? this.items,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class ExploreController extends StateNotifier<ExploreState> {
  final Ref ref;
  final Random _random = Random();

  ExploreController(this.ref) : super(ExploreState());

  Future<void> loadRandomMedia() async {
    state = state.copyWith(isLoading: true, error: null);

    try {
      final sources = ref.read(sourceConfigsProvider);
      if (sources.isEmpty) {
        state = state.copyWith(isLoading: false, error: '没有可用源站');
        return;
      }

      final allItems = <SourceMediaListing>[];
      final random = Random();

      // Get random items from each source
      for (final source in sources) {
        try {
          final cookie = ref.read(sourceCookiesProvider)[source.id];
          final extraHeaders = cookie != null ? {'Cookie': cookie} : null;

          // Get a random page
          final page = random.nextInt(5);
          final items = await ref.read(sourceRuntimeServiceProvider).search(
            source,
            keyword: '',
            page: page,
            extraHeaders: extraHeaders,
          );

          if (items.isNotEmpty) {
            // Pick random item
            final randomIndex = random.nextInt(items.length);
            final item = items[randomIndex];
            allItems.add(item);
          }
        } catch (e) {
          // Continue on error for each source
        }
      }

      // Shuffle and limit
      allItems.shuffle(random);
      final limitedItems = allItems.take(20).toList();

      state = ExploreState(items: [...state.items, ...limitedItems], isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  void clear() {
    state = ExploreState();
  }
}

class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({super.key});

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  final Set<String> _selectedSources = {};
  bool _selectAll = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sources = ref.read(sourceConfigsProvider);
      _selectedSources.addAll(sources.map((s) => s.id));
      // Load initial data
      ref.read(exploreProvider.notifier).loadRandomMedia();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(sourceConfigsProvider);
    final exploreState = ref.watch(exploreProvider);
    final cookies = ref.watch(sourceCookiesProvider);
    final filteredSources = _selectAll
        ? sources
        : sources.where((s) => _selectedSources.contains(s.id)).toList();

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => appShellScaffoldKey.currentState?.openDrawer(),
          ),
        ),
        title: const Text('疯狂探索'),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterDialog(context, sources),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.read(exploreProvider.notifier).clear();
              ref.read(exploreProvider.notifier).loadRandomMedia();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: exploreState.items.isEmpty && exploreState.isLoading
            ? const Center(child: CircularProgressIndicator())
            : exploreState.items.isEmpty
                ? Center(
                    child: GlassPanel(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.shuffle, size: 48),
                          const SizedBox(height: 12),
                          const Text('点击刷新随机内容'),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
                    itemCount: exploreState.items.length,
                    itemBuilder: (context, index) {
                      final item = exploreState.items[index];
                      // Determine which source this item belongs to
                      final source = sources.firstWhere(
                        (s) => item.detailUrl.startsWith(s.baseUrl),
                        orElse: () => sources.first,
                      );

                      final cookie = cookies[source.id];
                      final imageHeaders = _buildImageHeaders(source.headers, cookie);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Stack(
                          children: [
                            SourceMediaCard(
                              item: item,
                              sourceId: source.id,
                              sourceName: source.name,
                              imageHeaders: imageHeaders,
                              onTagTap: (tag) {},
                            ),
                            // Source label
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.primary,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  source.name,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
      ),
    );
  }

  Map<String, String>? _buildImageHeaders(Map<String, String> sourceHeaders, String? cookie) {
    if (sourceHeaders.isEmpty && (cookie == null || cookie.isEmpty)) {
      return null;
    }
    return {
      ...sourceHeaders,
      if (cookie != null && cookie.trim().isNotEmpty) 'Cookie': cookie.trim(),
    };
  }

  void _showFilterDialog(BuildContext context, List<SourceConfig> sources) {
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
}