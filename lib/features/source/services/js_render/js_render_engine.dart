/// Result of a JavaScript-rendered page fetch.
class JsRenderResult {
  const JsRenderResult({
    required this.html,
    required this.cookies,
    this.error,
  });

  final String html;
  final Map<String, String> cookies;
  final String? error;

  bool get isSuccess => error == null;
}

/// Abstract interface for JavaScript rendering engines.
/// Implementations can use WebView, external services, or other approaches.
abstract class JsRenderEngine {
  /// Fetches a URL and returns the JavaScript-rendered HTML.
  ///
  /// The [url] is the page to fetch.
  /// [extraHeaders] are additional headers to send with the request.
  /// [waitForSelector] is an optional CSS selector to wait for before returning.
  /// [waitForFunction] is an optional JavaScript function that should return true when ready.
  Future<JsRenderResult> fetchRenderedHtml(
    String url, {
    Map<String, String>? extraHeaders,
    String? waitForSelector,
    String? waitForFunction,
    Duration timeout = const Duration(seconds: 30),
  });

  /// Cleans up any resources held by this engine.
  void dispose() {}
}

/// Factory for creating JS render engines.
abstract class JsRenderEngineFactory {
  JsRenderEngine createEngine(String sourceId);
}
