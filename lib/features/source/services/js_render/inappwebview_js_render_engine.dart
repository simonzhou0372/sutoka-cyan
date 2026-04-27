import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'js_render_engine.dart';

/// A JS render engine that uses InAppWebView.
/// The controller must be provided via setController before use.
class InAppWebViewJsRenderEngine implements JsRenderEngine {
  InAppWebViewJsRenderEngine();

  bool _disposed = false;
  InAppWebViewController? _controller;

  void setController(InAppWebViewController controller) {
    _controller = controller;
  }

  InAppWebViewSettings get _settings => InAppWebViewSettings(
    javaScriptEnabled: true,
    useShouldOverrideUrlLoading: true,
    mediaPlaybackRequiresUserGesture: false,
    allowFileAccess: false,
    allowContentAccess: false,
    supportZoom: false,
    transparentBackground: true,
    mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
  );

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

    final controller = _controller;
    if (controller == null) {
      return const JsRenderResult(
        html: '',
        cookies: {},
        error: 'Controller not set',
      );
    }

    final completer = Completer<JsRenderResult>();
    final timeoutTimer = Timer(timeout, () {
      if (!completer.isCompleted) {
        completer.complete(const JsRenderResult(
          html: '',
          cookies: {},
          error: 'JS render timeout',
        ));
      }
    });

    try {
      await controller.setSettings(settings: _settings);

      // Prepare headers
      final headers = <String, String>{
        'User-Agent': extraHeaders?['User-Agent'] ?? 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
        ...?extraHeaders,
      };

      // Load URL
      await controller.loadUrl(
        urlRequest: URLRequest(
          url: WebUri(url),
          headers: headers,
        ),
      );

      // Wait for page to load
      await Future.delayed(const Duration(seconds: 5));

      if (kDebugMode) {
        debugPrint('[InAppWebViewJsRenderEngine] Page loaded, getting HTML...');
      }

      // Wait for selector if specified
      if (waitForSelector != null) {
        bool selectorFound = false;
        for (int i = 0; i < 10; i++) {
          try {
            final result = await controller.evaluateJavascript(
              source: 'document.querySelector("$waitForSelector") !== null',
            );
            if (result == true) {
              selectorFound = true;
              if (kDebugMode) {
                debugPrint('[InAppWebViewJsRenderEngine] Selector "$waitForSelector" found');
              }
              break;
            }
          } catch (_) {}
          await Future.delayed(const Duration(milliseconds: 500));
        }
        if (!selectorFound) {
          if (kDebugMode) {
            debugPrint('[InAppWebViewJsRenderEngine] Selector "$waitForSelector" not found');
          }
        }
      }

      // Additional wait for lazy content
      await Future.delayed(const Duration(milliseconds: 1000));

      // Trigger hover events on all thumbnail elements to load lazy images
      // E-Hentai uses mouseover events to load thumbnail URLs into style attribute
      try {
        await controller.evaluateJavascript(source: '''
          (function() {
            var thumbs = document.querySelectorAll('.glthumb');
            thumbs.forEach(function(thumb) {
              // Trigger mouseover event to load image
              var event = new MouseEvent('mouseover', {
                bubbles: true,
                cancelable: true,
                view: window
              });
              thumb.dispatchEvent(event);
            });
          })();
        ''');
        // Wait for images to load
        await Future.delayed(const Duration(milliseconds: 1500));
      } catch (e) {
        if (kDebugMode) {
          debugPrint('[InAppWebViewJsRenderEngine] Failed to trigger hover events: $e');
        }
      }

      // Get the HTML
      final html = await controller.getHtml();

      if (kDebugMode) {
        debugPrint('[InAppWebViewJsRenderEngine] HTML length: ${html?.length ?? 0}');
      }

      timeoutTimer.cancel();
      completer.complete(JsRenderResult(
        html: html ?? '',
        cookies: {},
      ));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('[InAppWebViewJsRenderEngine] Error: $e');
      }
      timeoutTimer.cancel();
      completer.complete(JsRenderResult(
        html: '',
        cookies: {},
        error: 'Error: $e',
      ));
    }

    return completer.future;
  }

  @override
  void dispose() {
    _disposed = true;
  }
}

/// Factory for InAppWebView-based JS render engines.
class InAppWebViewJsRenderEngineFactory implements JsRenderEngineFactory {
  final Map<String, InAppWebViewJsRenderEngine> _engines = {};

  @override
  InAppWebViewJsRenderEngine createEngine(String sourceId) {
    return _engines.putIfAbsent(sourceId, () => InAppWebViewJsRenderEngine());
  }
}

/// Global registry to connect WebView widgets with render engines.
class JsRenderEngineRegistry {
  static final JsRenderEngineRegistry _instance = JsRenderEngineRegistry._internal();
  factory JsRenderEngineRegistry() => _instance;
  JsRenderEngineRegistry._internal();

  final Map<String, InAppWebViewJsRenderEngine> _engines = {};
  InAppWebViewController? _controller;

  void registerEngine(String sourceId, InAppWebViewJsRenderEngine engine) {
    _engines[sourceId] = engine;
    if (_controller != null) {
      engine.setController(_controller!);
    }
  }

  void setController(InAppWebViewController controller) {
    _controller = controller;
    for (final engine in _engines.values) {
      engine.setController(controller);
    }
  }
}

/// A widget that provides a hidden InAppWebView for JS rendering.
/// Place this in your app's widget tree to enable JS rendering.
class InAppWebViewJsRenderWidget extends StatefulWidget {
  const InAppWebViewJsRenderWidget({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  State<InAppWebViewJsRenderWidget> createState() => _InAppWebViewJsRenderWidgetState();
}

class _InAppWebViewJsRenderWidgetState extends State<InAppWebViewJsRenderWidget> {
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          // Hidden WebView for JS rendering - positioned off-screen but functional
          Positioned(
            left: -9999,
            top: 0,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0,
                child: SizedBox(
                  width: 1,
                  height: 1,
                  child: InAppWebView(
                    initialSettings: InAppWebViewSettings(
                      javaScriptEnabled: true,
                      useShouldOverrideUrlLoading: true,
                      mediaPlaybackRequiresUserGesture: false,
                      transparentBackground: true,
                      mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
                    ),
                    onWebViewCreated: (controller) {
                      JsRenderEngineRegistry().setController(controller);
                    },
                    initialUrlRequest: URLRequest(url: WebUri('about:blank')),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
