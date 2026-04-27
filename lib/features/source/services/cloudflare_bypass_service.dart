import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_cookie_manager_flutter/webview_cookie_manager.dart';
import 'package:webview_flutter/webview_flutter.dart';

class CloudflareBypassResult {
  final String? clearanceCookie;
  final String? userAgent;
  final bool success;
  final String? error;

  const CloudflareBypassResult({
    this.clearanceCookie,
    this.userAgent,
    this.success = false,
    this.error,
  });
}

class CloudflareBypassService {
  CloudflareBypassService();

  static final _cookieManager = WebviewCookieManager();

  Future<CloudflareBypassResult> bypass(String url, {
    Duration timeout = const Duration(seconds: 45),
    String? initialUserAgent,
    int maxRetries = 2,
  }) async {
    if (kDebugMode) {
      debugPrint('[CloudflareBypass] Starting bypass for: $url');
    }

    CloudflareBypassResult? lastResult;

    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      if (kDebugMode) {
        debugPrint('[CloudflareBypass] Attempt $attempt of $maxRetries');
      }

      lastResult = await _attemptBypass(url, timeout: timeout, initialUserAgent: initialUserAgent);

      if (lastResult.success) {
        return lastResult;
      }

      if (attempt < maxRetries) {
        await Future.delayed(const Duration(seconds: 2));
      }
    }

    return lastResult ?? const CloudflareBypassResult(
      success: false,
      error: 'All bypass attempts failed',
    );
  }

  Future<CloudflareBypassResult> _attemptBypass(String url, {
    Duration timeout = const Duration(seconds: 45),
    String? initialUserAgent,
  }) async {
    final completer = Completer<CloudflareBypassResult>();
    WebViewController? controller;
    bool challengeSolved = false;
    Timer? timeoutTimer;
    bool connectionError = false;

    void completeBypass(bool success, [String? error]) async {
      if (completer.isCompleted) return;

      timeoutTimer?.cancel();

      try {
        if (!success) {
          completer.complete(CloudflareBypassResult(
            success: false,
            error: error ?? 'Challenge not solved',
          ));
          return;
        }

        String? clearanceCookie;
        String? userAgent;

        // Check for clearance cookies on the target domain
        final uri = Uri.parse(url);
        final baseDomain = '${uri.scheme}://${uri.host}/';

        try {
          final domainCookies = await _cookieManager.getCookies(baseDomain);
          for (final cookie in domainCookies) {
            if (cookie.name == '__cf_bm' || cookie.name == 'cf_clearance') {
              if (kDebugMode) {
                debugPrint('[CloudflareBypass] Found cookie ${cookie.name} on $baseDomain');
              }
              if (clearanceCookie == null) {
                clearanceCookie = '${cookie.name}=${cookie.value}';
              } else if (!clearanceCookie.contains(cookie.name)) {
                clearanceCookie += '; ${cookie.name}=${cookie.value}';
              }
            }
          }
        } catch (_) {}

        if (controller != null) {
          try {
            userAgent = await controller.getUserAgent();
          } catch (_) {}
        }

        if (clearanceCookie != null) {
          if (kDebugMode) {
            debugPrint('[CloudflareBypass] Clearance cookie obtained: $clearanceCookie');
          }
          completer.complete(CloudflareBypassResult(
            clearanceCookie: clearanceCookie,
            userAgent: userAgent ?? initialUserAgent,
            success: true,
          ));
        } else {
          // Only fail if no clearance cookie AND we had a connection error
          // SSL errors during load shouldn't fail the bypass if challenge was solved
          if (connectionError) {
            completer.complete(const CloudflareBypassResult(
              success: false,
              error: 'Connection error during bypass',
            ));
          } else {
            completer.complete(const CloudflareBypassResult(
              success: false,
              error: 'cf_clearance cookie not found',
            ));
          }
        }
      } catch (e) {
        completer.complete(CloudflareBypassResult(
          success: false,
          error: 'Failed to extract cookies: $e',
        ));
      }
    }

    try {
      controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onProgress: (progress) async {
              if (kDebugMode) {
                debugPrint('[CloudflareBypass] Progress: $progress%');
              }
              // Match Han1meViewer: wait until 90%+ then delay 1s before checking
              if (progress >= 90 && !challengeSolved) {
                await Future.delayed(const Duration(milliseconds: 1000));
                challengeSolved = true;

                // Check if challenge form is gone (similar to Han1meViewer's check)
                try {
                  final html = await controller!.runJavaScriptReturningResult(
                    'document.head.innerHTML'
                  ) as String? ?? '';
                  if (!html.contains('#challenge-form') &&
                      !html.contains('#challenge-success-text') &&
                      !html.contains('#challenge-error-text')) {
                    if (kDebugMode) {
                      debugPrint('[CloudflareBypass] Challenge appears solved, checking cookies...');
                    }
                    completeBypass(true);
                  } else {
                    if (kDebugMode) {
                      debugPrint('[CloudflareBypass] Challenge still present');
                    }
                  }
                } catch (e) {
                  // If JS evaluation fails, still try to get cookies
                  completeBypass(true);
                }
              }
            },
            onPageStarted: (webUrl) {
              if (kDebugMode) {
                debugPrint('[CloudflareBypass] Page started: $webUrl');
              }
            },
            onPageFinished: (webUrl) async {
              if (kDebugMode) {
                debugPrint('[CloudflareBypass] Page finished: $webUrl');
              }
              if (challengeSolved) {
                return;
              }
              // If page finished and we haven't solved yet, try checking cookies anyway
              if (!webUrl.contains('cloudflare.com')) {
                await Future.delayed(const Duration(milliseconds: 500));
                completeBypass(true);
              }
            },
            onWebResourceError: (error) {
              if (kDebugMode) {
                debugPrint('[CloudflareBypass] WebResourceError: ${error.description}');
              }
              final desc = error.description.toLowerCase();
              if (desc.contains('connection') ||
                  desc.contains('ssl') ||
                  desc.contains('net::') ||
                  desc.contains('handshake')) {
                connectionError = true;
              }
            },
          ),
        );

      // Configure WebView - matching Han1meViewer's settings
      await controller.setBackgroundColor(const Color(0xFFF4F8FF));

      // Set User-Agent
      if (initialUserAgent != null) {
        await controller.setUserAgent(initialUserAgent);
      }

      if (kDebugMode) {
        debugPrint('[CloudflareBypass] Loading URL: $url');
      }
      await controller.loadRequest(Uri.parse(url));

      timeoutTimer = Timer(timeout, () {
        if (kDebugMode) {
          debugPrint('[CloudflareBypass] Timeout reached');
        }
        if (!completer.isCompleted) {
          completeBypass(true); // Try with cookies anyway
        }
      });

    } catch (e) {
      if (!completer.isCompleted) {
        completer.complete(CloudflareBypassResult(
          success: false,
          error: 'WebView error: $e',
        ));
      }
    }

    return completer.future;
  }

  static Future<List<dynamic>> getCookies(String url) async {
    return _cookieManager.getCookies(url);
  }

  static Future<void> clearCookies() async {
    await _cookieManager.clearCookies();
  }
}
