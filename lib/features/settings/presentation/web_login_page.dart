import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_cookie_manager_flutter/webview_cookie_manager.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/providers/app_providers.dart';

class WebLoginPage extends ConsumerStatefulWidget {
  const WebLoginPage({
    super.key,
    required this.source,
  });

  final SourceConfig source;

  @override
  ConsumerState<WebLoginPage> createState() => _WebLoginPageState();
}

class _WebLoginPageState extends ConsumerState<WebLoginPage> {
  late final WebViewController _controller;
  final _cookieManager = WebviewCookieManager();
  bool _saving = false;
  String _currentUrl = '';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (url) {
            setState(() {
              _currentUrl = url;
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.source.homepage));
  }

  @override
  Widget build(BuildContext context) {
    if (!_supportsEmbeddedLogin) {
      return Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back_rounded),
                ),
                const SizedBox(height: 12),
                Text(
                  '当前平台暂不支持内置网页登录自动同步认证信息。',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(
                  'Windows 端如果要做到自动同步，需要接入专门的桌面 WebView 读取方案。'
                  '现在仍建议先在手机端用内置网页登录，或者暂时手动注入认证信息。',
                ),
              ],
            ),
          ),
        ),
      );
    }

    final authMode = widget.source.auth.mode;
    final authModeLabel = authMode == 'jwt' ? 'Token' : 'Cookie';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: Text(
                      '${widget.source.name} 网页登录',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _saving ? null : _captureAuth,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text('完成登录 ($authModeLabel)'),
                  ),
                ],
              ),
            ),
            Expanded(child: WebViewWidget(controller: _controller)),
          ],
        ),
      ),
    );
  }

  bool get _supportsEmbeddedLogin {
    if (kIsWeb) {
      return false;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> _captureAuth() async {
    setState(() {
      _saving = true;
    });
    try {
      final authMode = widget.source.auth.mode;

      if (authMode == 'jwt') {
        // Extract JWT token from localStorage via JavaScript
        await _captureJwtToken();
      } else {
        // Default: extract cookies
        await _captureCookies();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('同步失败: $error')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<void> _captureJwtToken() async {
    // Read jwt-token from localStorage
    final result = await _controller.runJavaScriptReturningResult(
      'localStorage.getItem("jwt-token")',
    );

    if (result.toString() == 'null') {
      throw Exception('未找到登录凭证。请先在网页中完成登录，然后点击"完成登录"。');
    }

    // Remove quotes if present (JavaScript returns string with quotes)
    var cleanToken = result.toString();
    if (cleanToken.startsWith('"') && cleanToken.endsWith('"')) {
      cleanToken = cleanToken.substring(1, cleanToken.length - 1);
    }

    if (cleanToken.isEmpty) {
      throw Exception('未找到登录凭证。请先在网页中完成登录。');
    }

    await ref
        .read(sourceJwtTokensProvider.notifier)
        .setToken(widget.source.id, cleanToken);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('登录凭证已同步到 App')),
      );
      Navigator.of(context).pop();
    }
  }

  Future<void> _captureCookies() async {
    final targetUrl = _currentUrl.isNotEmpty ? _currentUrl : widget.source.homepage;
    final cookies = await _cookieManager.getCookies(targetUrl);
    final cookieMap = <String, String>{};
    for (final cookie in cookies) {
      cookieMap[cookie.name] = cookie.value;
    }

    if (cookieMap.isEmpty) {
      throw Exception('当前没有读取到 Cookie，请确认你已经在网页中完成登录。');
    }

    await ref
        .read(sourceCookiesProvider.notifier)
        .setCookieParts(widget.source.id, cookieMap);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cookie 已同步到 App')),
      );
      Navigator.of(context).pop();
    }
  }
}
