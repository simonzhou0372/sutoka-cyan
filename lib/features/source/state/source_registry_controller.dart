import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/source_config.dart';
import '../services/source_import_service.dart';
import '../source_bundle.dart';

class SourceRegistryState {
  const SourceRegistryState({
    this.sources = const [],
    this.isBusy = false,
    this.message,
  });

  final List<SourceConfig> sources;
  final bool isBusy;
  final String? message;

  SourceRegistryState copyWith({
    List<SourceConfig>? sources,
    bool? isBusy,
    String? message,
  }) {
    return SourceRegistryState(
      sources: sources ?? this.sources,
      isBusy: isBusy ?? this.isBusy,
      message: message,
    );
  }
}

class SourceRegistryController extends StateNotifier<SourceRegistryState> {
  SourceRegistryController(this._importService)
      : super(const SourceRegistryState()) {
    Future<void>.microtask(importBundledSources);
  }

  final SourceImportService _importService;

  Future<void> importBundledSources() async {
    if (state.isBusy) {
      return;
    }

    state = state.copyWith(
      isBusy: true,
      message: '正在导入内置站点配置...',
    );

    try {
      final imported = <SourceConfig>[];
      for (final assetPath in bundledSourceAssetPaths) {
        final raw = await rootBundle.loadString(assetPath);
        imported.add(_importService.importRawJson(raw).config);
      }
      state = state.copyWith(
        isBusy: false,
        sources: _mergeById([...state.sources, ...imported]),
        message: '已导入 ${imported.length} 个站点配置',
      );
    } catch (error) {
      state = state.copyWith(
        isBusy: false,
        message: '导入失败: $error',
      );
    }
  }

  void importRawSource(String rawJson) {
    state = state.copyWith(
      isBusy: true,
      message: '正在解析 JSON...',
    );
    try {
      final result = _importService.importRawJson(rawJson);
      state = state.copyWith(
        isBusy: false,
        sources: _mergeById([...state.sources, result.config]),
        message: result.warnings.isEmpty
            ? '已导入 ${result.config.name}'
            : '已导入 ${result.config.name}，警告: ${result.warnings.join(', ')}',
      );
    } catch (error) {
      state = state.copyWith(
        isBusy: false,
        message: 'JSON 解析失败: $error',
      );
    }
  }

  List<SourceConfig> _mergeById(List<SourceConfig> input) {
    final map = <String, SourceConfig>{};
    for (final item in input) {
      map[item.id] = item;
    }
    return map.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  }
}
