import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../shared/models/source_config.dart';
import '../../../shared/providers/app_providers.dart';
import '../../source/services/source_oauth_service.dart';

class OAuthWebLoginPage extends ConsumerStatefulWidget {
  const OAuthWebLoginPage({
    super.key,
    required this.source,
  });

  final SourceConfig source;

  @override
  ConsumerState<OAuthWebLoginPage> createState() => _OAuthWebLoginPageState();
}

class _OAuthWebLoginPageState extends ConsumerState<OAuthWebLoginPage> {
  HttpServer? _callbackServer;
  bool _waitingForCallback = false;
  String? _callbackError;

  @override
  void initState() {
    super.initState();
    if (_supportsEmbeddedLogin) {
      _initWebView();
    }
    // Desktop OAuth is initiated from build() after first frame
  }

  void _initWebView() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            _checkForOAuthCallback(url);
          },
          onPageFinished: (url) {},
        ),
      );

    _webController = controller;

    if (widget.source.auth.oauth.enabled) {
      final authUrl = _oauthService.buildAuthorizationUrl(widget.source.auth.oauth);
      controller.loadRequest(Uri.parse(authUrl));
    } else {
      controller.loadRequest(Uri.parse(widget.source.homepage));
    }
  }

  WebViewController? _webController;
  final _oauthService = SourceOAuthService();
  bool _saving = false;

  void _checkForOAuthCallback(String url) {
    if (!widget.source.auth.oauth.enabled) return;

    final redirectUri = widget.source.auth.oauth.redirectUri ?? '';
    if (url.startsWith(redirectUri)) {
      final code = _oauthService.extractAuthCodeFromCallback(
        url,
        widget.source.auth.oauth.tokenPathInCallback,
      );
      if (code != null) {
        _exchangeCodeForToken(code);
      }
    }
  }

  Future<void> _exchangeCodeForToken(String code) async {
    if (_saving) return;
    setState(() { _saving = true; });

    try {
      final token = await _oauthService.exchangeCodeForToken(
        config: widget.source.auth.oauth,
        code: code,
      );

      await ref.read(sourceOAuthProvider.notifier).setToken(widget.source.id, token);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('OAuth 登录成功')),
        );
        Navigator.of(context).pop();
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OAuth 登录失败: $error')),
        );
        setState(() { _saving = false; });
      }
    }
  }

  @override
  void dispose() {
    _callbackServer?.close();
    super.dispose();
  }

  bool get _supportsEmbeddedLogin {
    if (kIsWeb) {
      return false;
    }
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> _startDesktopOAuth() async {
    if (_waitingForCallback) return;
    setState(() {
      _waitingForCallback = true;
      _callbackError = null;
    });

    try {
      // Start local HTTP server to catch callback
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _callbackServer = server;
      final port = server.port;
      final redirectUri = 'http://localhost:$port/callback';

      // Build auth URL with localhost redirect
      final authConfig = widget.source.auth.oauth;
      final params = {
        'client_id': authConfig.clientId ?? '',
        'redirect_uri': redirectUri,
        'response_type': 'code',
        'scope': authConfig.scopes.join(' '),
      };
      final queryString = params.entries
          .map((e) => '${Uri.encodeComponent(e.key)}=${Uri.encodeComponent(e.value)}')
          .join('&');
      final authUrl = '${authConfig.authorizationUrl}?$queryString';

      // Open browser for auth
      await launchUrl(Uri.parse(authUrl), mode: LaunchMode.externalApplication);

      // Wait for callback
      await for (final request in server) {
        final uri = request.uri;
        final code = uri.queryParameters[authConfig.tokenPathInCallback];

        request.response.statusCode = 200;
        request.response.headers.set('Content-Type', 'text/html');
        request.response.write('<html><body><h1>授权成功，可以关闭此页面了。</h1></body></html>');
        await request.response.close();

        if (code != null) {
          await _exchangeCodeForToken(code);
          break;
        } else {
          setState(() {
            _callbackError = '未收到授权码';
            _waitingForCallback = false;
          });
        }
      }
    } catch (e) {
      setState(() {
        _callbackError = 'OAuth 失败: $e';
        _waitingForCallback = false;
      });
    } finally {
      await _callbackServer?.close();
      _callbackServer = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    // Trigger desktop OAuth on first frame
    if (!_supportsEmbeddedLogin && !_waitingForCallback && _callbackError == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startDesktopOAuth();
      });
    }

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
                  '${widget.source.name} OAuth 登录',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (_waitingForCallback) ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  const Text('请在打开的浏览器中完成授权...'),
                ] else if (_callbackError != null) ...[
                  Text(
                    _callbackError!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _startDesktopOAuth,
                    child: const Text('重试'),
                  ),
                ] else ...[
                  const Text('即将打开浏览器进行授权...'),
                ],
              ],
            ),
          ),
        ),
      );
    }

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
                      '${widget.source.name} ${widget.source.auth.oauth.enabled ? "OAuth 登录" : "网页登录"}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: WebViewWidget(controller: _webController!)),
          ],
        ),
      ),
    );
  }
}
