import 'dart:convert';

import '../../../shared/models/source_config.dart';

class SourceImportResult {
  const SourceImportResult({
    required this.config,
    required this.warnings,
  });

  final SourceConfig config;
  final List<String> warnings;
}

class SourceImportService {
  SourceImportResult importRawJson(String rawJson) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Source JSON must be an object.');
    }

    final config = SourceConfig.fromJson(decoded);
    final warnings = validate(config);
    return SourceImportResult(config: config, warnings: warnings);
  }

  List<String> validate(SourceConfig config) {
    final warnings = <String>[];
    if (config.id.trim().isEmpty) {
      warnings.add('id is empty');
    }
    if (config.name.trim().isEmpty) {
      warnings.add('name is empty');
    }
    if (config.mediaTypes.isEmpty) {
      warnings.add('mediaTypes is empty');
    }
    if (config.search.itemSelectorOrPath.trim().isEmpty) {
      warnings.add('search.itemSelectorOrPath is empty');
    }
    if (config.resolve.pathTemplate.trim().isEmpty) {
      warnings.add('resolve.pathTemplate is empty');
    }
    return warnings;
  }
}
