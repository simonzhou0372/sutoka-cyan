import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:http/http.dart' as http;
import '../../../shared/models/source_config.dart';
import '../../../shared/models/source_runtime_models.dart';
import 'cloudflare_bypass_service.dart';
import 'js_render/js_render_engine.dart';

void _debugLog(String message, {String? sourceId}) {
  if (kDebugMode && (sourceId == null || _debugEnabledSources.contains(sourceId))) {
    debugPrint('[SourceRuntimeService] $message');
  }
}

const _debugEnabledSources = {'ehentai', 'pixiv', 'asmr_one'};

abstract class SourceHttpClient {
  Future<String> get(String url, {Map<String, String>? headers});
  Future<String> post(String url, {Map<String, String>? headers, String? body});
}

class DefaultSourceHttpClient implements SourceHttpClient {
  DefaultSourceHttpClient([http.Client? client]) : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<String> get(String url, {Map<String, String>? headers}) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Web 端会受到浏览器 CORS 和受限请求头限制，真实抓取与 Cookie 注入请改用 Windows、Android 或 iOS 运行。',
      );
    }

    try {
      final response = await _client.get(
        Uri.parse(url),
        headers: _sanitizeHeaders(headers),
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('请求失败: ${response.statusCode} $url');
      }
      return response.body;
    } on http.ClientException catch (error) {
      throw Exception(
        '网络抓取失败: ${error.message}。如果你当前跑在浏览器里，请切到 Windows/Android/iOS；'
        '如果已经是桌面或移动端，请检查网络、代理、站点可达性和 Cookie。',
      );
    }
  }

  @override
  Future<String> post(String url, {Map<String, String>? headers, String? body}) async {
    if (kIsWeb) {
      throw UnsupportedError(
        'Web 端会受到浏览器 CORS 和受限请求头限制，真实抓取与 Cookie 注入请改用 Windows/Android/iOS 运行。',
      );
    }

    try {
      final response = await _client.post(
        Uri.parse(url),
        headers: _sanitizeHeaders(headers),
        body: body,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('请求失败: ${response.statusCode} $url');
      }
      return response.body;
    } on http.ClientException catch (error) {
      throw Exception(
        '网络抓取失败: ${error.message}。如果你当前跑在浏览器里，请切到 Windows/Android/iOS；'
        '如果已经是桌面或移动端，请检查网络、代理、站点可达性和 Cookie。',
      );
    }
  }

  Map<String, String>? _sanitizeHeaders(Map<String, String>? headers) {
    if (headers == null) {
      return null;
    }
    return {
      for (final entry in headers.entries)
        if (!_blockedHeaderNames.contains(entry.key.toLowerCase()))
          entry.key: entry.value,
    };
  }

  static const _blockedHeaderNames = {
    'content-length',
    'connection',
    'host',
  };
}

/// A Cloudflare-aware HTTP client that automatically handles Cloudflare challenges.
/// It wraps another SourceHttpClient and adds Cloudflare clearance cookie handling.
class CloudflareAwareHttpClient implements SourceHttpClient {
  CloudflareAwareHttpClient({
    SourceHttpClient? inner,
    CloudflareBypassService? bypassService,
  })  : _inner = inner ?? DefaultSourceHttpClient(),
        _bypassService = bypassService ?? CloudflareBypassService();

  final SourceHttpClient _inner;
  final CloudflareBypassService _bypassService;
  String? _clearanceCookie;
  String? _userAgent;
  final Set<String> _bypassedDomains = {};

  @override
  Future<String> get(String url, {Map<String, String>? headers}) async {
    final uri = Uri.parse(url);
    final domain = uri.host;

    if (_clearanceCookie != null && _bypassedDomains.contains(domain)) {
      final newHeaders = {...?headers, 'Cookie': _clearanceCookie!};
      if (_userAgent != null) {
        newHeaders['User-Agent'] = _userAgent!;
      }
      return _inner.get(url, headers: newHeaders);
    }

    try {
      final body = await _inner.get(url, headers: headers);

      // Check if response body indicates Cloudflare challenge
      if (body.contains('cf-browser-verification') ||
          body.contains('cloudflare') ||
          body.contains('challenges.cloudflare.com')) {
        _debugLog('[CloudflareAware] Cloudflare challenge detected for $domain, attempting bypass...', sourceId: null);
        await _handleCloudflareBypass(url, headers);
        return get(url, headers: headers);
      }

      return body;
    } catch (e) {
      final errorStr = e.toString();
      if (errorStr.contains('请求失败: 403') || errorStr.contains('403')) {
        _debugLog('[CloudflareAware] 403 error, attempting Cloudflare bypass...', sourceId: null);
        await _handleCloudflareBypass(url, headers);
        return get(url, headers: headers);
      }
      rethrow;
    }
  }

  @override
  Future<String> post(String url, {Map<String, String>? headers, String? body}) async {
    return _inner.post(url, headers: headers, body: body);
  }

  Future<void> _handleCloudflareBypass(String url, Map<String, String>? headers) async {
    final domain = Uri.parse(url).host;

    if (_bypassedDomains.contains(domain)) {
      return;
    }

    _debugLog('[CloudflareAware] Starting Cloudflare bypass for $domain', sourceId: null);

    final result = await _bypassService.bypass(
      'https://$domain/',
      initialUserAgent: headers?['User-Agent'],
    );

    if (result.success && result.clearanceCookie != null) {
      _clearanceCookie = result.clearanceCookie;
      _userAgent = result.userAgent ?? _userAgent;
      _bypassedDomains.add(domain);
      _debugLog('[CloudflareAware] Successfully obtained clearance cookie for $domain', sourceId: null);
    } else {
      _debugLog('[CloudflareAware] Failed to bypass Cloudflare: ${result.error}', sourceId: null);
      throw Exception('Cloudflare bypass failed: ${result.error}');
    }
  }
}

class SourceRuntimeService {
  SourceRuntimeService({
    SourceHttpClient? client,
    JsRenderEngineFactory? jsRenderEngineFactory,
  })  : _client = client ?? DefaultSourceHttpClient(),
        _jsRenderEngineFactory = jsRenderEngineFactory;

  final SourceHttpClient _client;
  final Map<String, CloudflareAwareHttpClient> _cloudflareClients = {};
  final JsRenderEngineFactory? _jsRenderEngineFactory;
  final Map<String, JsRenderEngine> _jsRenderEngines = {};
  String? _currentEnrichmentCancelToken;

  SourceHttpClient _getClientForConfig(SourceConfig config) {
    if (config.cloudflare.enabled) {
      return _cloudflareClients.putIfAbsent(
        config.id,
        () => CloudflareAwareHttpClient(inner: _client),
      );
    }
    return _client;
  }

  JsRenderEngine _getJsEngineForConfig(SourceConfig config) {
    if (!_configSupportsJsRender(config)) {
      throw StateError('JS render not configured for source: ${config.id}');
    }
    return _jsRenderEngines.putIfAbsent(
      config.id,
      () => _jsRenderEngineFactory!.createEngine(config.id),
    );
  }

  bool _configSupportsJsRender(SourceConfig config) {
    return config.jsRender.enabled && _jsRenderEngineFactory != null;
  }

  Future<String> _fetchWithJsRender(
    SourceConfig config,
    String url, {
    Map<String, String>? headers,
  }) async {
    if (!_configSupportsJsRender(config)) {
      throw StateError('JS render not enabled for source: ${config.id}');
    }

    final engine = _getJsEngineForConfig(config);
    final result = await engine.fetchRenderedHtml(
      url,
      extraHeaders: headers,
      waitForSelector: config.jsRender.waitForSelector,
      waitForFunction: config.jsRender.waitForFunction,
      timeout: Duration(seconds: config.jsRender.timeoutSeconds),
    );

    if (!result.isSuccess) {
      throw Exception('JS render failed: ${result.error}');
    }

    return result.html;
  }

  /// Enriches listings with cover URLs fetched from detail pages.
  /// This is a fallback for sources like E-Hentai where covers are lazy-loaded
  /// and cannot be obtained from the search page directly.
  /// Set [cancelToken] to a unique value - if it changes during enrichment, callbacks are skipped.
  Future<List<SourceMediaListing>> enrichCoversFromDetailPages(
    SourceConfig config,
    List<SourceMediaListing> listings, {
    int batchSize = 5,
    void Function(List<SourceMediaListing> updated)? onBatchEnriched,
    String? cancelToken,
  }) async {
    if (listings.isEmpty) return listings;

    _debugLog('enrichCoversFromDetailPages() - starting enrichment for ${listings.length} listings, cancelToken=$cancelToken', sourceId: config.id);

    final enriched = List<SourceMediaListing>.from(listings);
    final client = _getClientForConfig(config);

    for (int i = 0; i < enriched.length; i += batchSize) {
      // Check cancellation
      if (cancelToken != null && _currentEnrichmentCancelToken != cancelToken) {
        _debugLog('enrichCoversFromDetailPages() - enrichment cancelled (token mismatch)', sourceId: config.id);
        return listings; // Return original un-enriched listings on cancellation
      }

      final batch = enriched.sublist(
        i,
        i + batchSize > enriched.length ? enriched.length : i + batchSize,
      );

      // Fetch detail pages concurrently for this batch
      final results = await Future.wait(
        batch.map((listing) async {
          try {
            // Skip if already has a valid cover URL (for non-EH sources where cover extraction works)
            // E-Hentai always needs enrichment since search page cover extraction is broken
            if (listing.coverUrl.isNotEmpty && config.id != 'ehentai') {
              return (listing, null);
            }

            final detailUrl = listing.detailUrl.isNotEmpty
                ? listing.detailUrl
                : _buildDetailUrl(config, listing.id);

            if (detailUrl.isEmpty) {
              return (listing, null);
            }

            String body;
            if (_configSupportsJsRender(config)) {
              body = await _fetchWithJsRender(
                config,
                detailUrl,
                headers: config.headers,
              );
            } else {
              body = await client.get(
                detailUrl,
                headers: config.headers,
              );
            }

            // Extract first gallery image URL
            String? coverUrl;
            if (config.resolve.galleryJumpPageSelectorOrPath != null) {
              // For sources with jump pages (E-Hentai), get image from jump page
              coverUrl = await _extractFirstImageFromJumpPage(config, body, client);
            } else {
              // For sources without jump pages, extract from detail page directly
              coverUrl = _extractFirstGalleryImageUrl(config, body);
            }
            return (listing, coverUrl);
          } catch (e) {
            _debugLog('enrichCoversFromDetailPages() - failed for "${listing.title}": $e', sourceId: config.id);
            return (listing, null);
          }
        }),
      );

      // Update listings with extracted cover URLs
      for (int j = 0; j < results.length; j++) {
        final (listing, coverUrl) = results[j];
        if (coverUrl != null && coverUrl.isNotEmpty) {
          enriched[i + j] = SourceMediaListing(
            id: listing.id,
            title: listing.title,
            subtitle: listing.subtitle,
            coverUrl: coverUrl,
            tags: listing.tags,
            detailUrl: listing.detailUrl,
          );
        }
      }

      // Notify callback after each batch so UI can update incrementally
      // Only notify if enrichment hasn't been cancelled
      if (onBatchEnriched != null && _currentEnrichmentCancelToken == cancelToken) {
        onBatchEnriched(List.from(enriched));
      }
    }

    return enriched;
  }

  /// Extracts the first gallery image URL from detail page HTML.
  /// Uses the galleryItemsSelectorOrPath pattern for E-Hentai.
  String _extractFirstGalleryImageUrl(SourceConfig config, String body) {
    try {
      final document = html_parser.parse(body);
      final root = document.documentElement;
      if (root == null) return '';

      final itemsSelector = config.resolve.galleryItemsSelectorOrPath;
      final urlSelector = config.resolve.galleryUrlSelectorOrPath;
      final attribute = config.resolve.galleryUrlAttribute ?? 'style';
      final extractionRegex = config.resolve.galleryUrlExtractionRegex;

      if (itemsSelector == null || itemsSelector.isEmpty) return '';

      final items = root.querySelectorAll(itemsSelector);
      if (items.isEmpty) return '';

      // Get the first item
      final firstItem = items.first;

      // Try to get URL from the item itself or its children
      dynamic target = firstItem;
      if (urlSelector != null && urlSelector.isNotEmpty) {
        target = firstItem.querySelector(urlSelector);
        if (target == null) target = firstItem;
      }

      var value = target.attributes[attribute] ?? '';
      if (value.isEmpty && attribute == 'src') {
        value = target.attributes['data-src'] ?? '';
      }

      String url = value.trim();
      if (extractionRegex != null && extractionRegex.isNotEmpty) {
        final regex = RegExp(extractionRegex);
        final match = regex.firstMatch(value);
        if (match != null && match.groupCount > 0) {
          url = match.group(1) ?? url;
        }
      }

      return url.isNotEmpty ? _makeAbsolute(config.baseUrl, url) : '';
    } catch (e) {
      _debugLog('_extractFirstGalleryImageUrl() - error: $e', sourceId: config.id);
      return '';
    }
  }

  /// Extracts the first image URL by fetching a jump page.
  /// Used for E-Hentai where detail pages contain links to jump pages with actual images.
  Future<String?> _extractFirstImageFromJumpPage(
    SourceConfig config,
    String detailBody,
    SourceHttpClient client,
  ) async {
    try {
      final document = html_parser.parse(detailBody);
      final root = document.documentElement;
      if (root == null) return null;

      // Use galleryItemsSelectorOrPath like _parseHtmlResolveWithJumpPages does
      final itemSelector = config.resolve.galleryItemsSelectorOrPath;
      if (itemSelector == null || itemSelector.isEmpty) return null;

      final items = root.querySelectorAll(itemSelector);
      if (items.isEmpty) {
        _debugLog('_extractFirstImageFromJumpPage() - no items found with selector: $itemSelector', sourceId: config.id);
        return null;
      }

      // Get first item's href directly
      final firstItem = items.first;
      final href = firstItem.attributes['href'];
      _debugLog('_extractFirstImageFromJumpPage() - first item href: $href', sourceId: config.id);
      if (href == null || href.isEmpty) return null;

      final absoluteJumpUrl = _makeAbsolute(config.baseUrl, href);
      _debugLog('_extractFirstImageFromJumpPage() - fetching jump page: $absoluteJumpUrl', sourceId: config.id);

      // Fetch the jump page
      final jumpBody = await client.get(
        absoluteJumpUrl,
        headers: config.headers,
      );

      // Extract image URL from jump page
      final jumpDoc = html_parser.parse(jumpBody);
      final imageSelector = config.resolve.galleryJumpPageImageSelectorOrPath ?? '#img';
      final imageElement = jumpDoc.querySelector(imageSelector);
      _debugLog('_extractFirstImageFromJumpPage() - image element found: ${imageElement != null}', sourceId: config.id);
      if (imageElement == null) return null;

      final imageUrl = imageElement.attributes[
          config.resolve.galleryJumpPageImageAttribute ?? 'src'];
      _debugLog('_extractFirstImageFromJumpPage() - imageUrl: $imageUrl', sourceId: config.id);
      if (imageUrl == null || imageUrl.isEmpty) return null;

      final finalUrl = _makeAbsolute(config.baseUrl, imageUrl);
      _debugLog('_extractFirstImageFromJumpPage() - final cover URL: $finalUrl', sourceId: config.id);
      return finalUrl;
    } catch (e) {
      _debugLog('_extractFirstImageFromJumpPage() - error: $e', sourceId: config.id);
      return null;
    }
  }

  Future<List<SourceMediaListing>> search(
    SourceConfig config, {
    required String keyword,
    int page = 1,
    Map<String, String>? extraHeaders,
  }) async {
    String effectiveKeyword = keyword;
    // Fall back to section defaultKeyword if keyword is empty and sections exist
    if (keyword.trim().isEmpty && config.search.sections.isNotEmpty) {
      final section = config.search.sections.firstWhere(
        (s) => s.id == (config.search.defaultSectionId ?? config.search.sections.first.id),
        orElse: () => config.search.sections.first,
      );
      if (section.defaultKeyword.isNotEmpty) {
        effectiveKeyword = section.defaultKeyword;
      }
    }

    // Use searchWithDisplayModeFallback to handle forceDisplayMode cookie
    return searchWithDisplayModeFallback(
      config,
      keyword: effectiveKeyword,
      page: page,
      extraHeaders: extraHeaders,
    );
  }

  Future<List<SourceMediaListing>> searchRaw(
    SourceConfig config, {
    required String pathTemplate,
    required String itemSelectorOrPath,
    Map<String, String>? extraHeaders,
    String? forceDisplayMode,
    String method = 'GET',
    String? bodyTemplate,
  }) async {
    final url = _makeAbsolute(config.baseUrl, pathTemplate);
    final client = _getClientForConfig(config);

    var headers = {...config.headers, ...?extraHeaders};
    if (forceDisplayMode != null && forceDisplayMode.isNotEmpty) {
      final existingCookie = headers['Cookie'] ?? '';
      final cleanCookie = existingCookie.replaceAll(RegExp(r'sl=[^;]*;?'), '').trim();
      final cookiePrefix = config.search.displayModeCookiePrefix ?? 'sl=dm_';
      headers['Cookie'] = '$cleanCookie;${cookiePrefix}$forceDisplayMode'.replaceFirst(';;', ';');
      _debugLog('searchRaw() - forced displayMode: $forceDisplayMode', sourceId: config.id);
    }
    _debugLog('searchRaw() - url: $url, method: $method', sourceId: config.id);

    String body;
    if (method == 'POST') {
      final bodyStr = bodyTemplate ?? '{}';
      body = await client.post(url, headers: headers, body: bodyStr);
    } else {
      if (_configSupportsJsRender(config) && config.search.responseType == SourceResponseType.html) {
        try {
          body = await _fetchWithJsRender(config, url, headers: headers);
          _debugLog('searchRaw() - using JS rendered content', sourceId: config.id);
        } catch (e) {
          _debugLog('searchRaw() - JS render failed, falling back to HTTP: $e', sourceId: config.id);
          body = await client.get(url, headers: headers);
        }
      } else {
        body = await client.get(url, headers: headers);
      }
    }

    return config.search.responseType == SourceResponseType.html
        ? _parseHtmlSearchRaw(config, body, itemSelectorOrPath)
        : _parseJsonSearchRaw(config, body, itemSelectorOrPath);
  }

  /// Searches with automatic display mode fallback.
  /// Tries display modes in order (config.displayModes), falls back to detail page enrichment if no covers found.
  Future<List<SourceMediaListing>> searchWithDisplayModeFallback(
    SourceConfig config, {
    required String keyword,
    int page = 1,
    Map<String, String>? extraHeaders,
    bool advsearch = false,
  }) async {
    // Build base path
    String effectiveKeyword = keyword;
    if (keyword.trim().isEmpty && config.search.sections.isNotEmpty) {
      final section = config.search.sections.firstWhere(
        (s) => s.id == (config.search.defaultSectionId ?? config.search.sections.first.id),
        orElse: () => config.search.sections.first,
      );
      if (section.defaultKeyword.isNotEmpty) {
        effectiveKeyword = section.defaultKeyword;
      }
    }

    var pathTemplate = config.search.pathTemplate
        .replaceAll('{{keyword}}', Uri.encodeQueryComponent(effectiveKeyword))
        .replaceAll('{{page}}', '$page');

    // Add advsearch=1 for multi-tag search if needed
    if (advsearch && config.search.advsearch) {
      pathTemplate = pathTemplate.replaceAll('{{#if advsearch}}&advsearch=1{{/if}}', '&advsearch=1');
    } else {
      pathTemplate = pathTemplate.replaceAll('{{#if advsearch}}&advsearch=1{{/if}}', '');
    }

    // Priority: 1. forceDisplayMode, 2. displayModes list, 3. default
    final String? forceMode = config.search.forceDisplayMode;
    final displayModes = config.search.displayModes;

    // Step 1: Try forceDisplayMode if configured
    if (forceMode != null && forceMode.isNotEmpty) {
      _debugLog('searchWithDisplayModeFallback() - using forceDisplayMode: $forceMode', sourceId: config.id);
      final listings = await searchRaw(
        config,
        pathTemplate: pathTemplate,
        itemSelectorOrPath: config.search.itemSelectorOrPath,
        extraHeaders: extraHeaders,
        forceDisplayMode: forceMode,
      );
      final coversFound = listings.where((l) => l.coverUrl.isNotEmpty).length;
      if (coversFound > 0) {
        return listings;
      }
    }

    // Step 2: Try displayModes list in order
    if (displayModes != null && displayModes.isNotEmpty) {
      for (final mode in displayModes) {
        if (forceMode != null && mode == forceMode) continue;  // Already tried
        final listings = await searchRaw(
          config,
          pathTemplate: pathTemplate,
          itemSelectorOrPath: config.search.itemSelectorOrPath,
          extraHeaders: extraHeaders,
          forceDisplayMode: mode,
        );
        final coversFound = listings.where((l) => l.coverUrl.isNotEmpty).length;
        _debugLog('searchWithDisplayModeFallback() - mode=$mode, got $coversFound covers', sourceId: config.id);
        if (coversFound > 0) {
          return listings;
        }
      }
    }

    // Step 3: Fall back to detail page enrichment
    _debugLog('searchWithDisplayModeFallback() - falling back to detail page enrichment', sourceId: config.id);
    final listings = await searchRaw(
      config,
      pathTemplate: pathTemplate,
      itemSelectorOrPath: config.search.itemSelectorOrPath,
      extraHeaders: extraHeaders,
      forceDisplayMode: null,
    );
    final sessionToken = DateTime.now().millisecondsSinceEpoch.toString();
    _currentEnrichmentCancelToken = sessionToken;
    return enrichCoversFromDetailPages(config, listings, cancelToken: sessionToken);
  }

  /// Cancels any in-progress background enrichment.
  /// Call this when the user navigates away from a page.
  void cancelBackgroundEnrichment() {
    _currentEnrichmentCancelToken = DateTime.now().millisecondsSinceEpoch.toString();
  }

  /// Enriches search results with cover URLs from detail pages.
  /// This is called automatically for sources that need it (e.g., E-Hentai).
  /// Set [enrichInBackground] to true to return search results immediately
  /// and update via [onBatchEnriched] callback as covers load.
  Future<List<SourceMediaListing>> searchWithCoverEnrichment(
    SourceConfig config, {
    required String keyword,
    int page = 1,
    Map<String, String>? extraHeaders,
    bool enrichInBackground = false,
    void Function(List<SourceMediaListing> updated)? onBatchEnriched,
    String? pathTemplateOverride,
    bool advsearch = false,
    String method = 'GET',
    String? bodyTemplate,
  }) async {
    List<SourceMediaListing> listings;
    if (pathTemplateOverride != null) {
      final forceMode = config.search.forceDisplayMode;
      listings = await searchRaw(
        config,
        pathTemplate: pathTemplateOverride,
        itemSelectorOrPath: config.search.itemSelectorOrPath,
        extraHeaders: extraHeaders,
        forceDisplayMode: forceMode,
        method: method,
        bodyTemplate: bodyTemplate,
      );
    } else {
      listings = await searchWithDisplayModeFallback(
        config,
        keyword: keyword,
        page: page,
        extraHeaders: extraHeaders,
        advsearch: advsearch,
      );
    }

    _debugLog('searchWithCoverEnrichment() - search returned ${listings.length} items, config.id=${config.id}', sourceId: config.id);
    return listings;
  }

  Future<SourceResolvedMedia> resolve(
    SourceConfig config, {
    required String id,
    Map<String, String>? extraHeaders,
  }) async {
    final client = _getClientForConfig(config);
    final headers = {
      ...config.headers,
      ...?extraHeaders,
    };
    _debugLog('resolve() - source=${config.id}, id=$id', sourceId: config.id);

    // Primary endpoint: work/metadata (title, description, cover, gallery)
    final url = _renderUrl(
      config.baseUrl,
      config.resolve.pathTemplate,
      {'id': id},
    );
    _debugLog('resolve() - work URL: $url', sourceId: config.id);
    _debugLog('resolve() - method: ${config.resolve.method}', sourceId: config.id);

    String workBody;
    if (config.resolve.method == 'POST') {
      final bodyTemplate = config.resolve.bodyTemplate ?? '{}';
      final bodyStr = _renderUrl(config.baseUrl, bodyTemplate, {'id': id});
      workBody = await client.post(url, headers: headers, body: bodyStr);
    } else {
      workBody = await client.get(url, headers: headers);
    }
    _debugLog('resolve() - work response body length: ${workBody.length}', sourceId: config.id);

    // For ASMR.one: fetch tracks endpoint separately for media file tree
    String? tracksBody;
    if (config.resolve.tracksPathTemplate != null) {
      final tracksUrl = _renderUrl(
        config.baseUrl,
        config.resolve.tracksPathTemplate!,
        {'id': id},
      );
      _debugLog('resolve() - tracks URL: $tracksUrl', sourceId: config.id);
      tracksBody = await client.get(tracksUrl, headers: headers);
      _debugLog('resolve() - tracks response body length: ${tracksBody.length}', sourceId: config.id);
    }

    // Check if we need to fetch jump pages for real image URLs
    if (config.resolve.galleryJumpPageSelectorOrPath != null) {
      return _parseHtmlResolveWithJumpPages(config, id, workBody, extraHeaders);
    }

    return config.resolve.responseType == SourceResponseType.html
        ? _parseHtmlResolve(config, id, workBody)
        : _parseJsonResolve(config, id, workBody, tracksBody: tracksBody);
  }

  Future<SourceResolvedMedia> _parseHtmlResolveWithJumpPages(
    SourceConfig config,
    String id,
    String body,
    Map<String, String>? extraHeaders,
  ) async {
    final document = html_parser.parse(body);

    // Use body or documentElement as root
    final root = document.body ?? document.documentElement;

    final title = _readHtmlValue(root, config.resolve.titleSelectorOrPath) ?? '';
    final description = _readHtmlValue(root, config.resolve.descriptionSelectorOrPath) ?? '';
    _debugLog('_parseHtmlResolveWithJumpPages() - title: "$title"', sourceId: config.id);

    // Extract jump page URLs from gallery items
    final jumpPageUrls = <String>[];
    final itemSelector = config.resolve.galleryItemsSelectorOrPath;
    _debugLog('_parseHtmlResolveWithJumpPages() - itemSelector: "$itemSelector", root: ${root == null ? "null" : "not null"}', sourceId: config.id);
    if (itemSelector != null && root != null) {
      final items = root.querySelectorAll(itemSelector);
      _debugLog('_parseHtmlResolveWithJumpPages() - found ${items.length} items', sourceId: config.id);
      for (final item in items) {
        // The item is already the <a> element, get href directly
        final href = item.attributes['href'];
        _debugLog('_parseHtmlResolveWithJumpPages() - item href: "$href"', sourceId: config.id);
        if (href != null && href.isNotEmpty) {
          jumpPageUrls.add(_makeAbsolute(config.baseUrl, href));
        }
      }
    }
    _debugLog('_parseHtmlResolveWithJumpPages() - found ${jumpPageUrls.length} jump page URLs', sourceId: config.id);

    // Fetch each jump page to get real image URLs
    final galleryUrls = <String>[];
    if (jumpPageUrls.isNotEmpty) {
      _debugLog('_parseHtmlResolveWithJumpPages() - fetching jump pages...', sourceId: config.id);
      final client = _getClientForConfig(config);
      final responses = await Future.wait(
        jumpPageUrls.map((url) async {
          try {
            final response = await client.get(
              url,
              headers: {...config.headers, ...?extraHeaders},
            );
            return response;
          } catch (e) {
            _debugLog('_parseHtmlResolveWithJumpPages() - failed to fetch $url: $e', sourceId: config.id);
            return '';
          }
        }),
      );

      // Parse each jump page for the image URL
      for (int i = 0; i < responses.length; i++) {
        final responseBody = responses[i];
        if (responseBody.isEmpty) continue;

        final jumpDoc = html_parser.parse(responseBody);
        final imageElement = jumpDoc.querySelector(config.resolve.galleryJumpPageImageSelectorOrPath ?? '#img');
        if (imageElement != null) {
          final imageUrl = imageElement.attributes[config.resolve.galleryJumpPageImageAttribute ?? 'src'];
          if (imageUrl != null && imageUrl.isNotEmpty) {
            final absoluteUrl = _makeAbsolute(config.baseUrl, imageUrl);
            galleryUrls.add(absoluteUrl);
            _debugLog('_parseHtmlResolveWithJumpPages() - image[$i]: $absoluteUrl', sourceId: config.id);
          }
        }
      }
    }
    _debugLog('_parseHtmlResolveWithJumpPages() - extracted ${galleryUrls.length} gallery URLs', sourceId: config.id);

    return SourceResolvedMedia(
      id: id,
      type: config.mediaTypes.first,
      title: title,
      description: description,
      coverUrl: _extractCoverUrl(
        root,
        config.resolve.coverSelectorOrPath,
        config.resolve.coverAttribute ?? 'src',
        config.resolve.coverExtractionRegex,
        config.baseUrl,
      ),
      galleryUrls: galleryUrls,
      streams: const [],
      downloads: const [],
    );
  }

  Future<List<SourceMediaListing>> favorites(
    SourceConfig config, {
    int page = 1,
    Map<String, String>? extraHeaders,
    String? userId,
    String? categoryId,
  }) async {
    if (config.favorites == null) {
      throw Exception('该源不支持收藏功能');
    }
    final urlVariables = {
      'page': '$page',
      'userId': userId ?? '',
      'category': categoryId ?? config.favorites!.defaultCategoryId ?? '',
    };
    final url = _renderUrl(
      config.baseUrl,
      config.favorites!.pathTemplate,
      urlVariables,
    );
    _debugLog('favorites() - source=${config.id}, page=$page, userId=$userId, category=$categoryId', sourceId: config.id);
    _debugLog('favorites() - constructed URL: $url', sourceId: config.id);

    String body;
    final client = _getClientForConfig(config);

    if (_configSupportsJsRender(config) && config.favorites!.responseType == SourceResponseType.html) {
      try {
        body = await _fetchWithJsRender(
          config,
          url,
          headers: {
            ...config.headers,
            ...?extraHeaders,
          },
        );
        _debugLog('favorites() - using JS rendered content', sourceId: config.id);
      } catch (e) {
        _debugLog('favorites() - JS render failed, falling back to HTTP: $e', sourceId: config.id);
        body = await client.get(
          url,
          headers: {
            ...config.headers,
            ...?extraHeaders,
          },
        );
      }
    } else {
      try {
        body = await client.get(
          url,
          headers: {
            ...config.headers,
            ...?extraHeaders,
          },
        );
      } catch (e) {
        _debugLog('favorites() - client.get() FAILED: $e', sourceId: config.id);
        rethrow;
      }
    }
    _debugLog('favorites() - headers sent: ${config.headers} + ${extraHeaders}', sourceId: config.id);
    _debugLog('favorites() - response body length: ${body.length}', sourceId: config.id);
    if (body.length < 500) {
      _debugLog('favorites() - response body preview: $body', sourceId: config.id);
    }

    List<SourceMediaListing> listings;
    try {
      listings = config.favorites!.responseType == SourceResponseType.html
          ? _parseHtmlFavorites(config, body)
          : _parseJsonFavorites(config, body);
    } catch (e) {
      _debugLog('favorites() - parsing FAILED: $e', sourceId: config.id);
      rethrow;
    }

    // If no covers found and displayModes configured, try each mode then fallback to enrichment
    final displayModes = config.favorites!.displayModes;
    final forceMode = config.favorites!.forceDisplayMode;
    if (displayModes != null && displayModes.isNotEmpty || forceMode != null) {
      final coversFound = listings.where((l) => l.coverUrl.isNotEmpty).length;
      if (coversFound == 0 || forceMode != null) {
        _debugLog('favorites() - no covers found or forceDisplayMode set, trying display mode fallback', sourceId: config.id);
        // Build display mode list with forceDisplayMode first
        final modesToTry = <String>[];
        if (forceMode != null && forceMode.isNotEmpty) {
          modesToTry.add(forceMode);
        }
        for (final mode in displayModes ?? []) {
          if (!modesToTry.contains(mode)) {
            modesToTry.add(mode);
          }
        }
        // Try each display mode
        for (final mode in modesToTry) {
          final cookiePrefix = config.favorites!.displayModeCookiePrefix ?? config.search.displayModeCookiePrefix ?? 'sl=dm_';
          final existingCookie = extraHeaders?['Cookie'] ?? config.headers['Cookie'] ?? '';
          final cleanCookie = existingCookie.replaceAll(RegExp(r'sl=[^;]*;?'), '').trim();
          final modeHeaders = {...config.headers, ...?extraHeaders, 'Cookie': '$cleanCookie;${cookiePrefix}$mode'};
          final modeBody = await client.get(url, headers: modeHeaders);
          final modeListings = _parseHtmlFavorites(config, modeBody);
          final modeCovers = modeListings.where((l) => l.coverUrl.isNotEmpty).length;
          _debugLog('favorites() - mode=$mode, got $modeCovers covers', sourceId: config.id);
          if (modeCovers > 0) {
            listings = modeListings;
            break;
          }
        }
        // If still no covers, fall back to detail page enrichment
        if (listings.where((l) => l.coverUrl.isNotEmpty).isEmpty) {
          _debugLog('favorites() - display modes failed, falling back to detail page enrichment', sourceId: config.id);
          final sessionToken = DateTime.now().millisecondsSinceEpoch.toString();
          _currentEnrichmentCancelToken = sessionToken;
          listings = await enrichCoversFromDetailPages(config, listings, cancelToken: sessionToken);
        }
      }
    }

    return listings;
  }

  List<SourceMediaListing> _parseHtmlSearchRaw(SourceConfig config, String body, String itemSelector) {
    final document = html_parser.parse(body);
    final items = document.querySelectorAll(itemSelector);
    if (config.id == 'ehentai') {
      debugPrint('_parseHtmlSearchRaw() - selector="$itemSelector", found ${items.length} items');
    }
    return items.map((item) {
      final linkElement = config.search.linkSelector == null
          ? item
          : item.querySelector(config.search.linkSelector!);
      final rawId = _readHtmlValue(
        item,
        config.search.idSelectorOrPath ?? config.search.linkSelector,
        attribute: config.search.linkAttribute ?? 'href',
      ) ?? '';
      final detailUrl = _buildDetailUrl(config, rawId);
      return SourceMediaListing(
        id: rawId,
        title: _readHtmlValue(item, config.search.titleSelectorOrPath) ?? '',
        subtitle: _readHtmlValue(item, config.search.subtitleSelectorOrPath) ?? '',
        coverUrl: _extractSearchCoverUrl(
          item,
          config.search.coverSelectorOrPath,
          config.search.coverAttribute ?? 'src',
          config.search.coverExtractionRegex,
          config.baseUrl,
        ),
        tags: _readHtmlValues(
          item,
          config.search.tagsSelectorOrPath,
          attribute: config.search.tagAttribute,
        ),
        detailUrl: detailUrl.isEmpty
            ? _makeAbsolute(
                config.baseUrl,
                linkElement?.attributes[config.search.linkAttribute ?? 'href'] ??
                    '',
              )
            : detailUrl,
      );
    }).toList();
  }

  List<SourceMediaListing> _parseJsonSearchRaw(SourceConfig config, String body, String itemSelector) {
    final decoded = jsonDecode(body);
    final items =
        (_readJsonValue(decoded, itemSelector) as List<dynamic>? ??
                const [])
            .cast<dynamic>();

    return items.map((item) {
      final rawId = '${_readJsonValue(item, config.search.idSelectorOrPath ?? '') ?? ''}';
      return SourceMediaListing(
        id: rawId,
        title: '${_readJsonValue(item, config.search.titleSelectorOrPath ?? '') ?? ''}',
        subtitle:
            '${_readJsonValue(item, config.search.subtitleSelectorOrPath ?? '') ?? ''}',
        coverUrl: _makeAbsolute(
          config.baseUrl,
          '${_readJsonValue(item, config.search.coverSelectorOrPath ?? '') ?? ''}',
        ),
        tags: _extractTagsFromItem(item, config.search.tagsSelectorOrPath),
        detailUrl: _buildDetailUrl(config, rawId),
      );
    }).toList();
  }

  List<String> _extractTagsFromItem(dynamic item, String? tagsPath) {
    if (tagsPath == null || tagsPath.isEmpty) return [];
    final tagsValue = _readJsonValue(item, tagsPath);
    if (tagsValue == null) return [];

    // ASMR.one has tags as array of objects with i18n structure
    // e.g. [{"id":222,"i18n":{"en-us":{"name":"TagName"},...}},...]
    // The selector "tags.i18n.en\\-us.name" returns List<Map> not List<String>
    if (tagsValue is List) {
      final first = tagsValue.firstOrNull;
      if (first is Map && first.containsKey('i18n')) {
        // ASMR.one style: extract nested name field from each tag object
        final results = <String>[];
        for (final tag in tagsValue) {
          if (tag is Map) {
            final name = _readJsonValue(tag, 'i18n.en-us.name');
            if (name != null && '$name'.isNotEmpty) {
              results.add('$name');
            }
          }
        }
        return results;
      }
      // Normal case: List of scalars
      return _normalizeStringList(tagsValue);
    }
    return _normalizeStringList(tagsValue);
  }

  List<SourceMediaListing> _parseHtmlFavorites(SourceConfig config, String body) {
    final document = html_parser.parse(body);
    final favConfig = config.favorites!;
    final items = document.querySelectorAll(favConfig.itemSelectorOrPath);
    _debugLog('_parseHtmlFavorites() - found ${items.length} items with selector: "${favConfig.itemSelectorOrPath}"', sourceId: config.id);
    if (items.isEmpty) {
      // Log first 500 chars of body for debugging
      final preview = body.length > 500 ? body.substring(0, 500) : body;
      _debugLog('_parseHtmlFavorites() - No items found. Body preview: $preview', sourceId: config.id);
    }
    return items.map((item) {
      final linkElement = favConfig.linkSelector == null
          ? item
          : item.querySelector(favConfig.linkSelector!);
      final rawId = _readHtmlValue(
        item,
        favConfig.idSelectorOrPath ?? favConfig.linkSelector,
        attribute: favConfig.linkAttribute ?? 'href',
      ) ?? '';
      _debugLog('_parseHtmlFavorites() - rawId from selector: "$rawId"', sourceId: config.id);
      // Apply idExtractionRegex if configured (for extracting ID from element ID attribute like "RJ01564822")
      var extractedId = rawId;
      if (favConfig.idExtractionRegex != null && favConfig.idExtractionRegex!.isNotEmpty) {
        final extracted = _extractWithRegex(rawId, favConfig.idExtractionRegex!);
        if (extracted != null) {
          extractedId = extracted;
          _debugLog('_parseHtmlFavorites() - after idExtractionRegex "${favConfig.idExtractionRegex}": "$extractedId"', sourceId: config.id);
        }
      }
      final detailUrl = _buildDetailUrl(config, extractedId);
      final itemTitle = _readHtmlValue(item, favConfig.titleSelectorOrPath) ?? '';
      final coverUrl = _extractSearchCoverUrl(
        item,
        favConfig.coverSelectorOrPath,
        favConfig.coverAttribute ?? 'src',
        favConfig.coverExtractionRegex,
        config.baseUrl,
      );
      _debugLog('_parseHtmlFavorites() - id=$extractedId, title="$itemTitle", cover="$coverUrl"', sourceId: config.id);
      return SourceMediaListing(
        id: extractedId,
        title: itemTitle,
        subtitle: _readHtmlValue(item, favConfig.subtitleSelectorOrPath) ?? '',
        coverUrl: coverUrl,
        tags: _readHtmlValues(
          item,
          favConfig.tagsSelectorOrPath,
          attribute: favConfig.tagAttribute,
        ),
        detailUrl: detailUrl.isEmpty
            ? _makeAbsolute(
                config.baseUrl,
                linkElement?.attributes[favConfig.linkAttribute ?? 'href'] ?? '',
              )
            : detailUrl,
      );
    }).toList();
  }

  List<SourceMediaListing> _parseJsonFavorites(SourceConfig config, String body) {
    final decoded = jsonDecode(body);
    final favConfig = config.favorites!;
    final items =
        (_readJsonValue(decoded, favConfig.itemSelectorOrPath) as List<dynamic>? ??
                const [])
            .cast<dynamic>();

    return items.map((item) {
      final rawId = '${_readJsonValue(item, favConfig.idSelectorOrPath ?? '') ?? ''}';
      return SourceMediaListing(
        id: rawId,
        title: '${_readJsonValue(item, favConfig.titleSelectorOrPath ?? '') ?? ''}',
        subtitle:
            '${_readJsonValue(item, favConfig.subtitleSelectorOrPath ?? '') ?? ''}',
        coverUrl: _makeAbsolute(
          config.baseUrl,
          '${_readJsonValue(item, favConfig.coverSelectorOrPath ?? '') ?? ''}',
        ),
        tags: _normalizeStringList(
          _readJsonValue(item, favConfig.tagsSelectorOrPath ?? ''),
        ),
        detailUrl: _buildDetailUrl(config, rawId),
      );
    }).toList();
  }

  SourceResolvedMedia _parseHtmlResolve(
    SourceConfig config,
    String id,
    String body,
  ) {
    final document = html_parser.parse(body);
    final root = document.documentElement;

    final title = _readHtmlValue(root, config.resolve.titleSelectorOrPath) ?? '';
    final description = _readHtmlValue(root, config.resolve.descriptionSelectorOrPath) ?? '';
    _debugLog('_parseHtmlResolve() - title selector: "${config.resolve.titleSelectorOrPath}", result: "$title"', sourceId: config.id);
    _debugLog('_parseHtmlResolve() - description selector: "${config.resolve.descriptionSelectorOrPath}", result: "$description"', sourceId: config.id);

    final galleryUrls = _extractGalleryUrls(
      root,
      config.resolve.galleryItemsSelectorOrPath,
      config.resolve.galleryUrlAttribute ?? 'src',
      config.resolve.galleryUrlExtractionRegex,
      config.baseUrl,
      sourceId: config.id,
      urlSelector: config.resolve.galleryUrlSelectorOrPath,
    );
    _debugLog('_parseHtmlResolve() - galleryUrls extracted: ${galleryUrls.length}', sourceId: config.id);

    return SourceResolvedMedia(
      id: id,
      type: config.mediaTypes.first,
      title: title,
      description: description,
      coverUrl: _extractCoverUrl(
        root,
        config.resolve.coverSelectorOrPath,
        config.resolve.coverAttribute ?? 'src',
        config.resolve.coverExtractionRegex,
        config.baseUrl,
      ),
      galleryUrls: galleryUrls,
      streams: _readResolvedLinksFromHtml(
        root,
        config.resolve.streamItemsSelectorOrPath,
        config.resolve.streamUrlSelectorOrPath,
        config.resolve.streamUrlAttribute ?? 'href',
        config.resolve.streamLabelSelectorOrPath,
        config.baseUrl,
      ),
      downloads: _readResolvedLinksFromHtml(
        root,
        config.resolve.downloadItemsSelectorOrPath,
        config.resolve.downloadUrlSelectorOrPath,
        config.resolve.downloadUrlAttribute ?? 'href',
        config.resolve.downloadLabelSelectorOrPath,
        config.baseUrl,
      ),
    );
  }

  SourceResolvedMedia _parseJsonResolve(
    SourceConfig config,
    String id,
    String body, {
    List<String> currentPath = const [],
    String? tracksBody,
  }) {
    final resolveConfig = config.resolve;
    final decoded = jsonDecode(body);

    // Use tracksBody for streams if available (ASMR.one dual-API mode)
    final streamsSourceBody = tracksBody ?? body;
    final streamsDecoded = jsonDecode(streamsSourceBody);
    final streamItems =
        _readJsonList(streamsDecoded, resolveConfig.streamItemsSelectorOrPath);

    final galleryItems =
        _readJsonList(decoded, resolveConfig.galleryItemsSelectorOrPath);
    final downloadItems =
        _readJsonList(decoded, resolveConfig.downloadItemsSelectorOrPath);

    return SourceResolvedMedia(
      id: id,
      type: config.mediaTypes.first,
      title:
          '${_readJsonValue(decoded, config.resolve.titleSelectorOrPath ?? '') ?? ''}',
      description:
          '${_readJsonValue(decoded, config.resolve.descriptionSelectorOrPath ?? '') ?? ''}',
      coverUrl: _makeAbsolute(
        config.baseUrl,
        '${_readJsonValue(decoded, config.resolve.coverSelectorOrPath ?? '') ?? ''}',
      ),
      galleryUrls: galleryItems
          .map(
            (item) => _makeAbsolute(
              config.baseUrl,
              '${_readJsonValue(item, config.resolve.galleryUrlSelectorOrPath ?? '') ?? ''}',
            ),
          )
          .where((item) => item.isNotEmpty)
          .toList(),
      streams: streamItems
          .map(
            (item) {
              final itemType = config.resolve.streamTypeSelectorOrPath != null
                  ? '${_readJsonValue(item, config.resolve.streamTypeSelectorOrPath ?? '') ?? 'file'}'
                  : 'file';
              return SourceResolvedLink(
                label:
                    '${_readJsonValue(item, config.resolve.streamLabelSelectorOrPath ?? '') ?? '播放'}',
                url: _makeAbsolute(
                  config.baseUrl,
                  '${_readJsonValue(item, config.resolve.streamUrlSelectorOrPath ?? '') ?? ''}',
                ),
                type: itemType,
                children: _parseFolderChildren(item, resolveConfig, config, true),
              );
            },
          )
          .where((item) => item.url.isNotEmpty || item.type == 'folder')
          .toList(),
      downloads: downloadItems
          .map(
            (item) {
              final itemType = config.resolve.downloadTypeSelectorOrPath != null
                  ? '${_readJsonValue(item, config.resolve.downloadTypeSelectorOrPath ?? '') ?? 'file'}'
                  : 'file';
              return SourceResolvedLink(
                label:
                    '${_readJsonValue(item, config.resolve.downloadLabelSelectorOrPath ?? '') ?? '下载'}',
                url: _makeAbsolute(
                  config.baseUrl,
                  '${_readJsonValue(item, config.resolve.downloadUrlSelectorOrPath ?? '') ?? ''}',
                ),
                type: itemType,
                children: _parseFolderChildren(item, resolveConfig, config, true),
              );
            },
          )
          .where((item) => item.url.isNotEmpty || item.type == 'folder')
          .toList(),
      currentPath: currentPath,
      hasMore: streamItems.isNotEmpty || downloadItems.isNotEmpty,
    );
  }

  List<SourceResolvedLink> _parseFolderChildren(
    dynamic item,
    SourceResolveConfig resolveConfig,
    SourceConfig config,
    bool isStream,
  ) {
    final childrenSelector = resolveConfig.folderChildrenSelectorOrPath;
    if (childrenSelector == null) return [];
    final children = _readJsonList(item, childrenSelector);
    final labelPath = isStream
        ? resolveConfig.streamLabelSelectorOrPath ?? 'title'
        : resolveConfig.downloadLabelSelectorOrPath ?? 'title';
    final urlPath = isStream
        ? resolveConfig.streamUrlSelectorOrPath ?? 'url'
        : resolveConfig.downloadUrlSelectorOrPath ?? 'url';
    final typePath = isStream
        ? resolveConfig.streamTypeSelectorOrPath ?? 'type'
        : resolveConfig.downloadTypeSelectorOrPath ?? 'type';

    return children
        .map(
          (child) {
            final childType = '${_readJsonValue(child, typePath) ?? 'file'}';
            final childUrl = '${_readJsonValue(child, urlPath) ?? ''}';
            return SourceResolvedLink(
              label: '${_readJsonValue(child, labelPath) ?? ''}',
              url: _makeAbsolute(config.baseUrl, childUrl),
              type: childType,
              children: childType == 'folder'
                  ? _parseFolderChildren(child, resolveConfig, config, isStream)
                  : [],
            );
          },
        )
        .where((link) => link.label.isNotEmpty)
        .toList();
  }

  List<SourceResolvedLink> _readResolvedLinksFromHtml(
    dynamic root,
    String? itemSelector,
    String? urlSelector,
    String urlAttribute,
    String? labelSelector,
    String baseUrl,
  ) {
    if (itemSelector == null) {
      return const [];
    }
    final items = root.querySelectorAll(itemSelector);
    return items
        .map((item) {
          final target = urlSelector == null ? item : item.querySelector(urlSelector);
          final url = target?.attributes[urlAttribute] ?? '';
          if (url.isEmpty) {
            return null;
          }
          return SourceResolvedLink(
            label: labelSelector == null
                ? target?.text.trim() ?? '链接'
                : (_readHtmlValue(item, labelSelector) ?? '链接'),
            url: _makeAbsolute(baseUrl, url),
          );
        })
        .whereType<SourceResolvedLink>()
        .toList();
  }

  String _buildDetailUrl(SourceConfig config, String rawId) {
    _debugLog('_buildDetailUrl() - config.id=${config.id}, rawId=$rawId', sourceId: config.id);
    // If rawId is already a full URL, return it directly
    if (rawId.startsWith('http://') || rawId.startsWith('https://')) {
      _debugLog('_buildDetailUrl() - rawId is full URL, returning as-is', sourceId: config.id);
      return rawId;
    }
    final template = config.search.detailPathTemplate ?? config.resolve.pathTemplate;
    _debugLog('_buildDetailUrl() - template=$template', sourceId: config.id);
    if (template.isEmpty) {
      final result = _makeAbsolute(config.baseUrl, rawId);
      _debugLog('_buildDetailUrl() - no template, result=$result', sourceId: config.id);
      return result;
    }
    final result = _renderUrl(config.baseUrl, template, {'id': rawId});
    _debugLog('_buildDetailUrl() - final result=$result', sourceId: config.id);
    return result;
  }

  String _renderUrl(
    String baseUrl,
    String template,
    Map<String, String> variables,
  ) {
    // Don't log _renderUrl as it's called too frequently, filter at entry point instead
    if (template.startsWith('http://') || template.startsWith('https://')) {
      return _replaceTemplate(template, variables);
    }
    return _makeAbsolute(baseUrl, _replaceTemplate(template, variables));
  }

  String _replaceTemplate(String value, Map<String, String> variables) {
    var result = value;
    variables.forEach((key, val) {
      result = result.replaceAll('{{$key}}', val);
    });
    return result;
  }

  String _makeAbsolute(String baseUrl, String value) {
    if (value.isEmpty) {
      return '';
    }
    if (value.startsWith('http://') || value.startsWith('https://')) {
      return value;
    }
    if (value.startsWith('//')) {
      return 'https:$value';
    }
    final normalizedBase = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
    final normalizedValue = value.startsWith('/') ? value.substring(1) : value;
    return '$normalizedBase$normalizedValue';
  }

  String? _readHtmlValue(dynamic root, String? selector, {String? attribute}) {
    if (selector == null || selector.isEmpty) {
      return null;
    }
    final element = root.querySelector(selector);
    if (element == null) {
      return null;
    }
    if (attribute != null) {
      return element.attributes[attribute];
    }
    return element.text.trim();
  }

  String _extractCoverUrl(
    dynamic root,
    String? selector,
    String attribute,
    String? extractionRegex,
    String baseUrl,
  ) {
    if (selector == null || selector.isEmpty) {
      return '';
    }
    final element = root.querySelector(selector);
    if (element == null) {
      return '';
    }
    var value = element.attributes[attribute] ?? '';
    // Fallback to data-src for lazy-loaded images
    if (value.isEmpty && attribute == 'src') {
      value = element.attributes['data-src'] ?? '';
    }
    String url = value.trim();
    if (extractionRegex != null && extractionRegex.isNotEmpty) {
      final regex = RegExp(extractionRegex);
      final match = regex.firstMatch(value);
      if (match != null && match.groupCount > 0) {
        url = match.group(1) ?? url;
      }
    }
    return url.isNotEmpty ? _makeAbsolute(baseUrl, url) : '';
  }

  String? _extractWithRegex(String input, String regexPattern) {
    try {
      final regex = RegExp(regexPattern);
      final match = regex.firstMatch(input);
      if (match != null && match.groupCount > 0) {
        return match.group(1);
      }
    } catch (e) {
      _debugLog('_extractWithRegex() - regex error: $e');
    }
    return null;
  }

  String _extractSearchCoverUrl(
    dynamic element,
    String? selector,
    String attribute,
    String? extractionRegex,
    String baseUrl,
  ) {
    if (selector == null || selector.isEmpty) {
      return '';
    }
    var target = element.querySelector(selector);
    if (target == null) {
      return '';
    }
    var value = target.attributes[attribute] ?? '';
    // Fallback to data-src for lazy-loaded images
    if (value.isEmpty && attribute == 'src') {
      value = target.attributes['data-src'] ?? '';
    }
    String url = value.trim();
    if (extractionRegex != null && extractionRegex.isNotEmpty) {
      final regex = RegExp(extractionRegex);
      final match = regex.firstMatch(value);
      if (match != null && match.groupCount > 0) {
        url = match.group(1) ?? url;
      }
    }
    return url.isNotEmpty ? _makeAbsolute(baseUrl, url) : '';
  }

  List<String> _readHtmlValues(dynamic root, String? selector, {String? attribute}) {
    if (selector == null || selector.isEmpty) {
      return const [];
    }
    final elements = root.querySelectorAll(selector);
    final results = <String>[];
    for (final element in elements) {
      final value =
          attribute == null ? element.text : (element.attributes[attribute] ?? '');
      final normalized = '$value'.trim();
      if (normalized.isNotEmpty) {
        results.add(normalized);
      }
    }
    return results;
  }

  List<String> _extractGalleryUrls(
    dynamic root,
    String? itemSelector,
    String attribute,
    String? extractionRegex,
    String baseUrl,
    {String? sourceId, String? urlSelector}
  ) {
    if (itemSelector == null || itemSelector.isEmpty) {
      _debugLog('_extractGalleryUrls() - empty selector', sourceId: sourceId);
      return const [];
    }
    final elements = root.querySelectorAll(itemSelector);
    _debugLog('_extractGalleryUrls() - found ${elements.length} elements with selector: "$itemSelector", urlSelector: "$urlSelector"', sourceId: sourceId);
    final results = <String>[];
    for (int i = 0; i < elements.length; i++) {
      final element = elements[i];
      // If urlSelector is specified, find child element first
      dynamic target = element;
      if (urlSelector != null && urlSelector.isNotEmpty) {
        target = element.querySelector(urlSelector);
        if (target == null) {
          _debugLog('_extractGalleryUrls() - element[$i] no child found with selector: "$urlSelector"', sourceId: sourceId);
          _debugLog('_extractGalleryUrls() - element[$i] innerHtml: "${element.innerHtml.substring(0, element.innerHtml.length > 200 ? 200 : element.innerHtml.length)}"', sourceId: sourceId);
          continue;
        }
      }
      var value = target.attributes[attribute] ?? '';
      // Fallback to data-src for lazy-loaded images
      if (value.isEmpty && attribute == 'src') {
        value = target.attributes['data-src'] ?? '';
      }
      _debugLog('_extractGalleryUrls() - element[$i] $attribute: "$value"', sourceId: sourceId);
      String? url;
      if (extractionRegex != null && extractionRegex.isNotEmpty) {
        final regex = RegExp(extractionRegex);
        final match = regex.firstMatch(value);
        if (match != null && match.groupCount > 0) {
          url = match.group(1);
          _debugLog('_extractGalleryUrls() - element[$i] regex matched: "$url"', sourceId: sourceId);
        } else {
          _debugLog('_extractGalleryUrls() - element[$i] regex no match on: "$value"', sourceId: sourceId);
        }
      } else {
        url = value.trim();
      }
      if (url != null && url.isNotEmpty) {
        final absoluteUrl = _makeAbsolute(baseUrl, url);
        results.add(absoluteUrl);
        _debugLog('_extractGalleryUrls() - element[$i] final url: "$absoluteUrl"', sourceId: sourceId);
      }
    }
    _debugLog('_extractGalleryUrls() - total extracted: ${results.length}', sourceId: sourceId);
    return results;
  }

  List<dynamic> _readJsonList(dynamic value, String? path) {
    if (path == null || path.isEmpty) {
      return const [];
    }
    final result = _readJsonValue(value, path);
    return result is List ? result.cast<dynamic>() : const [];
  }

  dynamic _readJsonValue(dynamic value, String path) {
    if (path.isEmpty) {
      return value;
    }
    dynamic current = value;
    final segments = _parsePathSegments(path);
    int i = 0;
    while (i < segments.length) {
      final segment = segments[i];
      if (current == null) {
        return null;
      }
      if (current is List) {
        final index = int.tryParse(segment);
        if (index != null && index >= 0 && index < current.length) {
          current = current[index];
          i++;
          continue;
        }
        // Apply remaining path to each element and collect results
        final remainingPath = segments.sublist(i + 1).join('.');
        final results = <dynamic>[];
        for (final item in current) {
          if (remainingPath.isEmpty) {
            results.add(item);
          } else {
            final subResult = _readJsonValue(item, remainingPath);
            if (subResult is List) {
              results.addAll(subResult);
            } else if (subResult != null) {
              results.add(subResult);
            }
          }
        }
        return results;
      }
      if (current is Map) {
        current = current[segment];
        i++;
        continue;
      }
      return null;
    }
    return current;
  }

  List<String> _parsePathSegments(String path) {
    // Handle escaped dots: use \- to represent a literal dot in key names
    // e.g., "tags.i18n.en\-us.name" -> ['tags', 'i18n', 'en-us', 'name']
    // In JSON, \\ represents a single backslash, so "en\\-us" in JSON source is the string "en\-us"
    // When we see a backslash followed by -, we output the - literally (no escape)
    final result = <String>[];
    final buffer = StringBuffer();
    bool escaped = false;
    for (int i = 0; i < path.length; i++) {
      final c = path[i];
      if (escaped) {
        if (c == '\\') {
          // Escaped backslash - output the backslash and stay in escaped mode
          // so next char is also literal
          buffer.write('\\');
          escaped = true; // remain escaped for next char
        } else if (c == '.') {
          // Escaped dot - output the dot as literal
          buffer.write('.');
          escaped = false;
        } else if (c == '-') {
          // Escaped hyphen - output hyphen as literal, end escape
          buffer.write('-');
          escaped = false;
        } else {
          // Unknown escape - output backslash then this char, end escape
          buffer.write('\\');
          buffer.write(c);
          escaped = false;
        }
      } else if (c == '\\') {
        escaped = true;
      } else if (c == '.') {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(c);
      }
    }
    if (buffer.isNotEmpty) {
      result.add(buffer.toString());
    }
    return result;
  }

  List<String> _normalizeStringList(dynamic value) {
    if (value == null) {
      return const [];
    }
    if (value is List) {
      return value.map((item) => '$item').where((item) => item.isNotEmpty).toList();
    }
    if (value is String && value.isNotEmpty) {
      return [value];
    }
    return const [];
  }
}

