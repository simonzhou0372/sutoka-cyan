import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_runtime_models.dart';
import '../../../shared/navigation/app_shell.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/glass_panel.dart';
import '../../../shared/widgets/source_media_card.dart';

final historyProvider = StateNotifierProvider<HistoryController, List<HistoryItem>>(
  (ref) => HistoryController(),
);

class HistoryItem {
  final SourceMediaListing listing;
  final String sourceId;
  final DateTime timestamp;

  HistoryItem({
    required this.listing,
    required this.sourceId,
    required this.timestamp,
  });
}

class HistoryController extends StateNotifier<List<HistoryItem>> {
  HistoryController() : super([]);

  void addToHistory(SourceMediaListing item, String sourceId) {
    // Remove if already exists
    state = state.where((i) => i.listing.id != item.id).toList();
    // Add to beginning
    state = [HistoryItem(listing: item, sourceId: sourceId, timestamp: DateTime.now()), ...state];
    // Keep max 100 items
    if (state.length > 100) {
      state = state.sublist(0, 100);
    }
  }
}

class HistoryPage extends ConsumerStatefulWidget {
  const HistoryPage({super.key});

  @override
  ConsumerState<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends ConsumerState<HistoryPage> {
  final Set<String> _selectedSources = {};
  bool _selectAll = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sources = ref.read(sourceConfigsProvider);
      _selectedSources.addAll(sources.map((s) => s.id));
    });
  }

  @override
  Widget build(BuildContext context) {
    final sources = ref.watch(sourceConfigsProvider);
    final historyItems = ref.watch(historyProvider);
    final cookies = ref.watch(sourceCookiesProvider);

    // Filter by selected sources
    final filteredItems = _selectAll
        ? historyItems
        : historyItems.where((item) => _selectedSources.contains(item.sourceId)).toList();

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => appShellScaffoldKey.currentState?.openDrawer(),
          ),
        ),
        title: const Text('历史记录'),
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            icon: const Icon(Icons.filter_list),
            onPressed: () => _showFilterDialog(context, sources),
          ),
        ],
      ),
      body: SafeArea(
        child: filteredItems.isEmpty
            ? Center(
                child: GlassPanel(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.history, size: 48),
                      const SizedBox(height: 12),
                      const Text('暂无历史记录'),
                      const SizedBox(height: 8),
                      const Text('访问过的详情页会记录在这里', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              )
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 156),
                itemCount: filteredItems.length,
                itemBuilder: (context, index) {
                  final item = filteredItems[index];
                  final source = sources.where((s) => s.id == item.sourceId).firstOrNull;
                  final cookie = cookies[item.sourceId];
                  final imageHeaders = _buildImageHeaders(source?.headers ?? {}, cookie);

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SourceMediaCard(
                      item: item.listing,
                      sourceId: item.sourceId,
                      sourceName: source?.name ?? item.sourceId,
                      imageHeaders: imageHeaders,
                      onTagTap: (tag) {},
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