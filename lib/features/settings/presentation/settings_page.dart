import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/navigation/app_shell.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/glass_panel.dart';
import 'web_login_page.dart';
import 'oauth_web_login_page.dart';

class _AuthButton extends ConsumerWidget {
  const _AuthButton({
    required this.source,
    required this.cookies,
    required this.onDialog,
    required this.onClear,
  });

  final SourceConfig source;
  final Map<String, String> cookies;
  final VoidCallback onDialog;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isJwt = source.auth.mode == 'jwt';
    final jwtTokens = ref.watch(sourceJwtTokensProvider);
    final hasAuth = isJwt
        ? jwtTokens[source.id]?.isNotEmpty == true
        : cookies[source.id]?.isNotEmpty == true;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        FilledButton.tonalIcon(
          onPressed: onDialog,
          icon: Icon(isJwt ? Icons.key_rounded : Icons.cookie_outlined),
          label: Text(
            hasAuth ? '更新 ${isJwt ? "Token" : "Cookie"}' : '注入 ${isJwt ? "Token" : "Cookie"}',
          ),
        ),
        if (hasAuth) ...[
          const SizedBox(width: 8),
          OutlinedButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('清除'),
          ),
        ],
      ],
    );
  }
}

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final registry = ref.watch(sourceRegistryProvider);
    final importedSources = ref.watch(sourceConfigsProvider);
    final cookies = ref.watch(sourceCookiesProvider);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      appBar: AppBar(
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => appShellScaffoldKey.currentState?.openDrawer(),
          ),
        ),
        title: const Text('设置'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 196),
        children: [
          _PathCard(
            title: '下载路径',
            value: settings.downloadPath,
            icon: Icons.folder_rounded,
            onPick: () => _pickDirectory(
              context,
              ref,
              isImagePath: false,
              currentValue: settings.downloadPath,
            ),
            onEdit: () => _showPathEditDialog(
              context,
              ref,
              title: '下载路径',
              initialValue: settings.downloadPath,
              isImagePath: false,
            ),
          ),
        const SizedBox(height: 14),
        _PathCard(
          title: '图片保存路径',
          value: settings.imageSavePath,
          icon: Icons.image_rounded,
          onPick: () => _pickDirectory(
            context,
            ref,
            isImagePath: true,
            currentValue: settings.imageSavePath,
          ),
          onEdit: () => _showPathEditDialog(
            context,
            ref,
            title: '图片保存路径',
            initialValue: settings.imageSavePath,
            isImagePath: true,
          ),
        ),
        const SizedBox(height: 14),
        _AppearanceCard(),
        const SizedBox(height: 14),
        GlassPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('源站配置导入')),
                  FilledButton(
                    onPressed: registry.isBusy
                        ? null
                        : () => ref
                            .read(sourceRegistryProvider.notifier)
                            .importBundledSources(),
                    child: const Text('导入内置源'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _showRawImportDialog(context, ref),
                child: const Text('粘贴 JSON 导入'),
              ),
              if (registry.message != null) ...[
                const SizedBox(height: 12),
                Text(registry.message!),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        ...importedSources.map(
          (source) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: GlassPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          source.name,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text('v${source.version}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(source.homepage),
                  const SizedBox(height: 6),
                  Text(source.notes.isEmpty ? source.description : source.notes),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (source.auth.mode == 'jwt' || source.auth.mode == 'cookie' || source.auth.mode == 'optional')
                        _AuthButton(
                          source: source,
                          cookies: cookies,
                          onDialog: () => _showAuthDialog(context, ref, source),
                          onClear: () {
                            if (source.auth.mode == 'jwt') {
                              ref.read(sourceJwtTokensProvider.notifier).clearToken(source.id);
                            } else {
                              ref.read(sourceCookiesProvider.notifier).clearCookie(source.id);
                            }
                          },
                        ),
                      FilledButton.tonalIcon(
                        onPressed: () => _openLogin(context, source),
                        icon: const Icon(Icons.language_rounded),
                        label: const Text('网页登录'),
                      ),
                    ],
                  ),
                  if (source.auth.mode == 'jwt') ...[
                    const SizedBox(height: 10),
                    Text('认证方式: JWT Token (LocalStorage)'),
                  ] else if (source.auth.mode == 'cookie') ...[
                    const SizedBox(height: 10),
                    Text('认证方式: Cookie'),
                  ] else if (source.auth.mode == 'oauth') ...[
                    const SizedBox(height: 10),
                    Text('认证方式: OAuth'),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    ));
  }

  Future<void> _launchLogin(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) {
      return;
    }
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openLogin(BuildContext context, SourceConfig source) async {
    // Use OAuth login page if OAuth is enabled (works on mobile WebView or desktop browser)
    if (source.auth.oauth.enabled) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => OAuthWebLoginPage(source: source),
        ),
      );
      return;
    }

    // Non-OAuth sources: only support embedded WebView on mobile
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      await _launchLogin(source.homepage);
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WebLoginPage(source: source),
      ),
    );
  }

  Future<void> _pickDirectory(
    BuildContext context,
    WidgetRef ref, {
    required bool isImagePath,
    required String currentValue,
  }) async {
    try {
      final selected = await getDirectoryPath(initialDirectory: currentValue);
      if (selected == null || selected.isEmpty) {
        return;
      }
      if (isImagePath) {
        await ref.read(appSettingsProvider.notifier).setImageSavePath(selected);
      } else {
        await ref.read(appSettingsProvider.notifier).setDownloadPath(selected);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('当前平台不支持目录选择器，请手动输入路径。')),
        );
      }
    }
  }

  Future<void> _showPathEditDialog(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required String initialValue,
    required bool isImagePath,
  }) async {
    final controller = TextEditingController(text: initialValue);
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            decoration: const InputDecoration(hintText: '输入保存路径'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                if (isImagePath) {
                  await ref
                      .read(appSettingsProvider.notifier)
                      .setImageSavePath(controller.text.trim());
                } else {
                  await ref
                      .read(appSettingsProvider.notifier)
                      .setDownloadPath(controller.text.trim());
                }
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showAuthDialog(
    BuildContext context,
    WidgetRef ref,
    SourceConfig source,
  ) async {
    if (source.auth.mode == 'jwt') {
      await _showJwtDialog(context, ref, source);
    } else {
      await _showCookieDialog(context, ref, source);
    }
  }

  Future<void> _showJwtDialog(
    BuildContext context,
    WidgetRef ref,
    SourceConfig source,
  ) async {
    final currentToken = ref.read(sourceJwtTokensProvider)[source.id] ?? '';
    final controller = TextEditingController(text: currentToken);
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('${source.name} JWT Token'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('在浏览器开发者工具中打开 https://asmr.one → Application → Local Storage → jwt-token，复制完整值粘贴到这里。'),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    hintText: 'eyJhbGciOiJIUzI1NiIs...',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(sourceJwtTokensProvider.notifier)
                    .setToken(source.id, controller.text);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showCookieDialog(
    BuildContext context,
    WidgetRef ref,
    SourceConfig source,
  ) async {
    final currentCookie = ref.read(sourceCookiesProvider)[source.id] ?? '';
    final controller = TextEditingController(text: currentCookie);
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('${source.name} Cookie'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  source.auth.cookieFields.isEmpty
                      ? '直接粘贴浏览器里的 Cookie Header。'
                      : '把浏览器里抓到的 Cookie Header 粘进来，建议包含: ${source.auth.cookieFields.join(', ')}',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  maxLines: 8,
                  decoration: const InputDecoration(
                    hintText: '例如: PHPSESSID=...; device_token=...;',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                await ref
                    .read(sourceCookiesProvider.notifier)
                    .setCookie(source.id, controller.text);
                if (context.mounted) {
                  Navigator.of(context).pop();
                }
              },
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showRawImportDialog(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('粘贴源站 JSON'),
          content: SizedBox(
            width: 520,
            child: TextField(
              controller: controller,
              maxLines: 16,
              decoration: const InputDecoration(
                hintText: '把站点配置 JSON 贴进来...',
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () {
                ref.read(sourceRegistryProvider.notifier).importRawSource(
                      controller.text,
                    );
                Navigator.of(context).pop();
              },
              child: const Text('导入'),
            ),
          ],
        );
      },
    );
  }
}

class _PathCard extends StatelessWidget {
  const _PathCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.onPick,
    required this.onEdit,
  });

  final String title;
  final String value;
  final IconData icon;
  final VoidCallback onPick;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(value),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton.tonalIcon(
                onPressed: onPick,
                icon: const Icon(Icons.folder_open_rounded),
                label: const Text('选择目录'),
              ),
              OutlinedButton.icon(
                onPressed: onEdit,
                icon: const Icon(Icons.edit_rounded),
                label: const Text('手动输入'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AppearanceCard extends ConsumerWidget {
  const _AppearanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsProvider);

    return GlassPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.palette_outlined),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  '外观设置',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Background Image
          Text(
            '背景图片',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  settings.backgroundImagePath ?? '未设置',
                  style: Theme.of(context).textTheme.bodyMedium,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                onPressed: () => _pickBackgroundImage(context, ref),
                icon: const Icon(Icons.image_outlined),
                label: const Text('选择'),
              ),
              if (settings.backgroundImagePath != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => ref
                      .read(appSettingsProvider.notifier)
                      .setBackgroundImage(null),
                  child: const Text('清除'),
                ),
              ],
            ],
          ),

          const SizedBox(height: 16),

          // Background Blur
          Text(
            '背景模糊: ${settings.backgroundBlur.toStringAsFixed(1)}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          Slider(
            value: settings.backgroundBlur,
            min: 0,
            max: 20,
            divisions: 40,
            onChanged: (value) => ref
                .read(appSettingsProvider.notifier)
                .setBackgroundBlur(value),
          ),

          const SizedBox(height: 8),

          // Background Overlay Color
          Text(
            '背景遮罩透明度',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          _OverlayColorPicker(
            currentColor: settings.backgroundOverlayColor,
            onColorChanged: (color) => ref
                .read(appSettingsProvider.notifier)
                .setBackgroundOverlayColor(color),
          ),

          const Divider(height: 32),

          // Custom Colors Toggle
          SwitchListTile(
            title: const Text('自定义主题色'),
            subtitle: const Text('覆盖默认的蓝粉配色'),
            value: settings.useCustomColors,
            onChanged: (value) => ref
                .read(appSettingsProvider.notifier)
                .setUseCustomColors(value),
            contentPadding: EdgeInsets.zero,
          ),

          if (settings.useCustomColors) ...[
            const SizedBox(height: 12),
            _ColorPickerRow(
              label: '主色调',
              currentColor: settings.accentColor,
              onColorChanged: (color) => ref
                  .read(appSettingsProvider.notifier)
                  .setAccentColor(color),
            ),
            const SizedBox(height: 12),
            _ColorPickerRow(
              label: '辅助色',
              currentColor: settings.secondaryColor,
              onColorChanged: (color) => ref
                  .read(appSettingsProvider.notifier)
                  .setSecondaryColor(color),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickBackgroundImage(BuildContext context, WidgetRef ref) async {
    try {
      final typeGroup = XTypeGroup(label: '图片');
      final file = await openFile(acceptedTypeGroups: [typeGroup]);
      if (file != null) {
        await ref.read(appSettingsProvider.notifier).setBackgroundImage(file.path);
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('当前平台不支持图片选择器')),
        );
      }
    }
  }
}

class _OverlayColorPicker extends StatelessWidget {
  const _OverlayColorPicker({
    required this.currentColor,
    required this.onColorChanged,
  });

  final int currentColor;
  final ValueChanged<int> onColorChanged;

  @override
  Widget build(BuildContext context) {
    final options = [
      (0x00000000, '无'),
      (0x40000000, '浅'),
      (0x80000000, '中'),
      (0xB3000000, '深'),
      (0xCC000000, '极深'),
    ];

    return Wrap(
      spacing: 8,
      children: options.map((option) {
        final isSelected = currentColor == option.$1;
        return ChoiceChip(
          label: Text(option.$2),
          selected: isSelected,
          onSelected: (_) => onColorChanged(option.$1),
          avatar: Container(
            width: 16,
            height: 16,
            decoration: BoxDecoration(
              color: Color(option.$1),
              border: Border.all(color: Colors.grey),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _ColorPickerRow extends StatelessWidget {
  const _ColorPickerRow({
    required this.label,
    required this.currentColor,
    required this.onColorChanged,
  });

  final String label;
  final int currentColor;
  final ValueChanged<int> onColorChanged;

  static const _presetColors = [
    0xFF4C7DFF, // Blue
    0xFFFF7A8A, // Pink
    0xFF7ED9C9, // Teal
    0xFFFFB74D, // Orange
    0xFF81C784, // Green
    0xFFBA68C8, // Purple
    0xFF64B5F6, // Light Blue
    0xFFE57373, // Red
    0xFF90A4AE, // Grey
    0xFF172033, // Dark
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(label, style: Theme.of(context).textTheme.bodyMedium),
        ),
        Expanded(
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _presetColors.map((color) {
              final isSelected = currentColor == color;
              return GestureDetector(
                onTap: () => onColorChanged(color),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Color(color),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? Colors.white : Colors.transparent,
                      width: 2,
                    ),
                    boxShadow: isSelected
                        ? [
                            BoxShadow(
                              color: Color(color).withValues(alpha: 0.5),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}
