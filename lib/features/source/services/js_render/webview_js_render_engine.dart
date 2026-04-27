import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_cookie_manager_flutter/webview_cookie_manager.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'js_render_engine.dart';

/// A JS render engine implementation using WebView.
class WebViewJsRenderEngine implements JsRenderEngine {
  WebViewJsRenderEngine({this.cookieManager}) {
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000));
  }

  final WebviewCookieManager? cookieManager;
  late final WebViewController _controller;
  bool _disposed = false;

  @override
  Future<JsRenderResult> fetchRenderedHtml(
    String url, {
    Map<String, String>? extraHeaders,
    String? waitForSelector,
    String? waitForFunction,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (_disposed) {
      return const JsRenderResult(
        html: '',
        cookies: {},
        error: 'Engine already disposed',
      );
    }

    final completer = Completer<JsRenderResult>();
    final timeoutTimer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.complete(JsRenderResult(
          html: '',
          cookies: {},
          error: 'JS render timeout after $timeout',
        ));
      }
    });

    String? lastError;

    // Configure the controller
    await _controller.setNavigationDelegate(
      NavigationDelegate(
        onPageStarted: (startUrl) {
          if (kDebugMode) {
            debugPrint('[WebViewJsRenderEngine] Page started: $startUrl');
          }
        },
        onPageFinished: (finishUrl) async {
          if (kDebugMode) {
            debugPrint('[WebViewJsRenderEngine] Page finished: $finishUrl');
          }

          try {
            // First verify page has actual content (not just an error page)
            final title = await _controller.runJavaScriptReturningResult('document.title') as String? ?? '';
            if (kDebugMode) {
              debugPrint('[WebViewJsRenderEngine] Page title: "$title"');
            }

            // If we got an error before, the content might be invalid
            if (lastError != null && (title.isEmpty || title == 'Error')) {
              if (kDebugMode) {
                debugPrint('[WebViewJsRenderEngine] Skipping due to previous error with title "$title"');
              }
              return;
            }

            // Wait for optional selector or function
            if (waitForSelector != null) {
              final exists = await _waitForSelector(waitForSelector);
              if (!exists) {
                lastError = 'Selector not found: $waitForSelector';
                if (kDebugMode) {
                  debugPrint('[WebViewJsRenderEngine] Selector "$waitForSelector" not found');
                }
                return;
              }
              if (kDebugMode) {
                debugPrint('[WebViewJsRenderEngine] Selector "$waitForSelector" found!');
              }
            }

            if (waitForFunction != null) {
              final result = await _controller.runJavaScriptReturningResult(waitForFunction);
              if (result != true) {
                lastError = 'Wait function returned non-true';
                return;
              }
            }

            // Give a small delay for any lazy-loaded content
            await Future.delayed(const Duration(milliseconds: 500));

            // Get HTML content
            if (kDebugMode) {
              debugPrint('[WebViewJsRenderEngine] Getting HTML...');
            }
            final html = await _controller.runJavaScriptReturningResult(
              'document.documentElement.outerHTML',
            );
            final htmlStr = html.toString().replaceAll('\\n', '\n').replaceAll('\\"', '"');
            if (kDebugMode) {
              debugPrint('[WebViewJsRenderEngine] HTML length: ${htmlStr.length}');
            }

            // Get cookies
            final cookies = <String, String>{};
            if (cookieManager != null) {
              try {
                final webViewCookies = await cookieManager!.getCookies(url);
                for (final cookie in webViewCookies) {
                  cookies[cookie.name] = cookie.value;
                }
              } catch (e) {
                if (kDebugMode) {
                  debugPrint('[WebViewJsRenderEngine] Failed to get cookies: $e');
                }
              }
            }

            timeoutTimer.cancel();
            completer.complete(JsRenderResult(
              html: htmlStr,
              cookies: cookies,
            ));
          } catch (e) {
            lastError = 'Error during page finish: $e';
            if (kDebugMode) {
              debugPrint('[WebViewJsRenderEngine] $lastError');
            }
          }
        },
        onWebResourceError: (error) {
          lastError = 'WebResourceError: ${error.description}';
          if (kDebugMode) {
            debugPrint('[WebViewJsRenderEngine] $lastError');
          }
        },
        onNavigationRequest: (request) {
          return NavigationDecision.navigate;
        },
      ),
    );

    // Set headers if provided
    if (extraHeaders != null && extraHeaders.isNotEmpty) {
      final userAgent = extraHeaders['User-Agent'];
      if (userAgent != null) {
        await _controller.setUserAgent(userAgent);
      }
    }

    // Load the URL
    await _controller.loadRequest(Uri.parse(url), headers: extraHeaders ?? {});

    final result = await completer.future;
    return result;
  }

  Future<bool> _waitForSelector(String selector, {int maxAttempts = 10}) async {
    for (int i = 0; i < maxAttempts; i++) {
      try {
        final result = await _controller.runJavaScriptReturningResult(
          'document.querySelector("$selector") !== null',
        );
        if (result == true) {
          return true;
        }
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 200));
    }
    return false;
  }

  WebViewController get controller => _controller;

  @override
  void dispose() {
    _disposed = true;
  }
}

/// Factory for WebView-based JS render engines.
class WebViewJsRenderEngineFactory implements JsRenderEngineFactory {
  WebViewJsRenderEngineFactory({this.cookieManager});

  final WebviewCookieManager? cookieManager;

  @override
  WebViewJsRenderEngine createEngine(String sourceId) {
    return WebViewJsRenderEngine(cookieManager: cookieManager);
  }
}
