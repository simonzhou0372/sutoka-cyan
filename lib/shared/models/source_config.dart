import 'media_type.dart';
import 'detail_layout_config.dart';

enum SourceResponseType { html, json }

class SourceSection {
  const SourceSection({
    required this.id,
    required this.label,
    required this.defaultKeyword,
    this.sortOptions = const [],
  });

  final String id;
  final String label;
  final String defaultKeyword;
  final List<SourceSortOption> sortOptions;

  factory SourceSection.fromJson(Map<String, dynamic> json) {
    final sortOptionsList = (json['sortOptions'] as List<dynamic>?) ?? [];
    return SourceSection(
      id: json['id'] as String,
      label: json['label'] as String,
      defaultKeyword: json['defaultKeyword'] as String? ?? '',
      sortOptions: sortOptionsList
          .map((s) => SourceSortOption.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SourceSortOption {
  const SourceSortOption({
    required this.id,
    required this.label,
    required this.pathTemplate,
    this.method = 'GET',
    this.bodyTemplate,
  });

  final String id;
  final String label;
  final String pathTemplate;
  final String method;
  final String? bodyTemplate;

  factory SourceSortOption.fromJson(Map<String, dynamic> json) {
    return SourceSortOption(
      id: json['id'] as String,
      label: json['label'] as String,
      pathTemplate: json['pathTemplate'] as String,
      method: json['method'] as String? ?? 'GET',
      bodyTemplate: json['bodyTemplate'] as String?,
    );
  }
}

SourceResponseType _responseTypeFromJson(String value) {
  return SourceResponseType.values.firstWhere(
    (type) => type.name == value,
    orElse: () => SourceResponseType.html,
  );
}

List<MediaType> _mediaTypesFromJson(List<dynamic> raw) {
  return raw
      .map(
        (item) => MediaType.values.firstWhere(
          (type) => type.name == '$item',
          orElse: () => MediaType.image,
        ),
      )
      .toList();
}

class SourceOAuthConfig {
  const SourceOAuthConfig({
    this.enabled = false,
    this.authorizationUrl,
    this.tokenUrl,
    this.clientId,
    this.clientSecret,
    this.redirectUri,
    this.scopes = const [],
    this.tokenPathInCallback = 'code',
  });

  final bool enabled;
  final String? authorizationUrl;
  final String? tokenUrl;
  final String? clientId;
  final String? clientSecret;
  final String? redirectUri;
  final List<String> scopes;
  // The query parameter key in the callback URL that contains the auth code
  // e.g., "code" means the callback will be like https://callback?code=XXX
  final String tokenPathInCallback;

  factory SourceOAuthConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SourceOAuthConfig();
    return SourceOAuthConfig(
      enabled: json['enabled'] as bool? ?? false,
      authorizationUrl: json['authorizationUrl'] as String?,
      tokenUrl: json['tokenUrl'] as String?,
      clientId: json['clientId'] as String?,
      clientSecret: json['clientSecret'] as String?,
      redirectUri: json['redirectUri'] as String?,
      scopes: (json['scopes'] as List<dynamic>?)?.map((e) => '$e').toList() ?? const [],
      tokenPathInCallback: json['tokenPathInCallback'] as String? ?? 'code',
    );
  }
}

class SourceAuthConfig {
  const SourceAuthConfig({
    required this.mode,
    required this.required,
    this.cookieFields = const [],
    this.oauth = const SourceOAuthConfig(),
    this.jwtToken,
  });

  final String mode;
  final bool required;
  final List<String> cookieFields;
  final SourceOAuthConfig oauth;
  final String? jwtToken;

  factory SourceAuthConfig.fromJson(Map<String, dynamic> json) {
    return SourceAuthConfig(
      mode: json['mode'] as String? ?? 'none',
      required: json['required'] as bool? ?? false,
      cookieFields: (json['cookieFields'] as List<dynamic>? ?? const [])
          .map((item) => '$item')
          .toList(),
      oauth: SourceOAuthConfig.fromJson(json['oauth'] as Map<String, dynamic>?),
      jwtToken: json['jwtToken'] as String?,
    );
  }
}

class SourceTagCategory {
  const SourceTagCategory({
    required this.id,
    required this.label,
    required this.prefix,
  });

  final String id;
  final String label;
  final String prefix;

  factory SourceTagCategory.fromJson(Map<String, dynamic> json) {
    return SourceTagCategory(
      id: json['id'] as String,
      label: json['label'] as String,
      prefix: json['prefix'] as String,
    );
  }
}

class SourceSearchConfig {
  const SourceSearchConfig({
    required this.responseType,
    required this.pathTemplate,
    required this.itemSelectorOrPath,
    this.nextPageSelectorOrPath,
    this.idSelectorOrPath,
    this.titleSelectorOrPath,
    this.subtitleSelectorOrPath,
    this.coverSelectorOrPath,
    this.coverAttribute,
    this.coverExtractionRegex,
    this.tagsSelectorOrPath,
    this.linkSelector,
    this.linkAttribute,
    this.tagAttribute,
    this.detailPathTemplate,
    // Cover image selector - for nested image elements like E-Hentai's div.glthumb > img
    this.coverImageSelectorOrPath,
    // Home page sections
    this.sections = const [],
    // Default section id
    this.defaultSectionId,
    // Force a specific display mode regardless of user's cookie preference
    // Useful when a mode like Extended has all required fields (covers + tags)
    this.forceDisplayMode,
    // Display mode(s) to try in order when forceDisplayMode fails or is not set
    this.displayModes,
    // Cookie prefix for display mode, e.g., "sl=dm_" for E-Hentai
    this.displayModeCookiePrefix,
    // Tag categories for search filtering (e.g., tag, circle, artist for asmr.one)
    this.tagCategories = const [],
    // Whether to append advsearch=1 for multi-tag search (E-Hentai)
    this.advsearch = false,
  });

  final SourceResponseType responseType;
  final String pathTemplate;
  final String itemSelectorOrPath;
  final String? nextPageSelectorOrPath;
  final String? idSelectorOrPath;
  final String? titleSelectorOrPath;
  final String? subtitleSelectorOrPath;
  final String? coverSelectorOrPath;
  final String? coverAttribute;
  final String? coverExtractionRegex;
  final String? tagsSelectorOrPath;
  final String? linkSelector;
  final String? linkAttribute;
  final String? tagAttribute;
  final String? detailPathTemplate;
  final String? coverImageSelectorOrPath;
  final List<SourceSection> sections;
  final String? defaultSectionId;
  final String? forceDisplayMode;  // e.g., "e" - always use this mode
  final List<String>? displayModes;  // e.g., ["t", "e"] - tried in order
  final String? displayModeCookiePrefix;  // e.g., "sl=dm_"
  final List<SourceTagCategory> tagCategories;
  final bool advsearch;

  factory SourceSearchConfig.fromJson(Map<String, dynamic> json) {
    final sectionsList = (json['sections'] as List<dynamic>?) ?? [];
    final sections = sectionsList
        .map((s) => SourceSection.fromJson(s as Map<String, dynamic>))
        .toList();

    final tagCategoriesList = (json['tagCategories'] as List<dynamic>?) ?? [];
    final tagCategories = tagCategoriesList
        .map((c) => SourceTagCategory.fromJson(c as Map<String, dynamic>))
        .toList();

    return SourceSearchConfig(
      responseType: _responseTypeFromJson(
        json['responseType'] as String? ?? 'html',
      ),
      pathTemplate: json['pathTemplate'] as String,
      itemSelectorOrPath: json['itemSelectorOrPath'] as String,
      nextPageSelectorOrPath: json['nextPageSelectorOrPath'] as String?,
      idSelectorOrPath: json['idSelectorOrPath'] as String?,
      titleSelectorOrPath: json['titleSelectorOrPath'] as String?,
      subtitleSelectorOrPath: json['subtitleSelectorOrPath'] as String?,
      coverSelectorOrPath: json['coverSelectorOrPath'] as String?,
      coverAttribute: json['coverAttribute'] as String?,
      coverExtractionRegex: json['coverExtractionRegex'] as String?,
      tagsSelectorOrPath: json['tagsSelectorOrPath'] as String?,
      linkSelector: json['linkSelector'] as String?,
      linkAttribute: json['linkAttribute'] as String?,
      tagAttribute: json['tagAttribute'] as String?,
      detailPathTemplate: json['detailPathTemplate'] as String?,
      coverImageSelectorOrPath: json['coverImageSelectorOrPath'] as String?,
      sections: sections,
      defaultSectionId: json['defaultSectionId'] as String?,
      forceDisplayMode: json['forceDisplayMode'] as String?,
      displayModes: (json['displayModes'] as List<dynamic>?)?.map((e) => '$e').toList(),
      displayModeCookiePrefix: json['displayModeCookiePrefix'] as String?,
      tagCategories: tagCategories,
      advsearch: json['advsearch'] as bool? ?? false,
    );
  }
}

class SourceResolveConfig {
  const SourceResolveConfig({
    required this.responseType,
    required this.pathTemplate,
    this.method = 'GET',  // HTTP method: GET or POST
    this.bodyTemplate,    // Request body for POST (JSON)
    this.titleSelectorOrPath,
    this.descriptionSelectorOrPath,
    this.coverSelectorOrPath,
    this.coverAttribute,
    this.coverExtractionRegex,
    this.galleryItemsSelectorOrPath,
    this.galleryUrlSelectorOrPath,
    this.galleryUrlAttribute,
    this.galleryUrlExtractionRegex,
    this.streamItemsSelectorOrPath,
    this.streamUrlSelectorOrPath,
    this.streamUrlAttribute,
    this.streamLabelSelectorOrPath,
    this.streamTypeSelectorOrPath,
    this.downloadItemsSelectorOrPath,
    this.downloadUrlSelectorOrPath,
    this.downloadUrlAttribute,
    this.downloadLabelSelectorOrPath,
    this.downloadTypeSelectorOrPath,
    // Jump page mode: for sites like E-Hentai where gallery items link to intermediate jump pages
    this.galleryJumpPageSelectorOrPath,
    this.galleryJumpPageUrlAttribute,
    this.galleryJumpPageImageSelectorOrPath,
    this.galleryJumpPageImageAttribute,
    // Folder navigation for tree-like structures
    this.folderChildrenSelectorOrPath,
    this.folderIdSelectorOrPath,
    // For ASMR.one: separate endpoint for tracks/media
    this.tracksPathTemplate,
  });

  final SourceResponseType responseType;
  final String pathTemplate;
  final String method;  // GET or POST
  final String? bodyTemplate;  // JSON body template for POST
  final String? titleSelectorOrPath;
  final String? descriptionSelectorOrPath;
  final String? coverSelectorOrPath;
  final String? coverAttribute;
  final String? coverExtractionRegex;
  final String? galleryItemsSelectorOrPath;
  final String? galleryUrlSelectorOrPath;
  final String? galleryUrlAttribute;
  final String? galleryUrlExtractionRegex;
  final String? streamItemsSelectorOrPath;
  final String? streamUrlSelectorOrPath;
  final String? streamUrlAttribute;
  final String? streamLabelSelectorOrPath;
  final String? streamTypeSelectorOrPath;
  final String? downloadItemsSelectorOrPath;
  final String? downloadUrlSelectorOrPath;
  final String? downloadUrlAttribute;
  final String? downloadLabelSelectorOrPath;
  final String? downloadTypeSelectorOrPath;
  // Jump page fields
  final String? galleryJumpPageSelectorOrPath;
  final String? galleryJumpPageUrlAttribute;
  final String? galleryJumpPageImageSelectorOrPath;
  final String? galleryJumpPageImageAttribute;
  // Folder navigation
  final String? folderChildrenSelectorOrPath;
  final String? folderIdSelectorOrPath;
  // For ASMR.one: separate endpoint for tracks/media
  final String? tracksPathTemplate;

  factory SourceResolveConfig.fromJson(Map<String, dynamic> json) {
    return SourceResolveConfig(
      responseType: _responseTypeFromJson(
        json['responseType'] as String? ?? 'html',
      ),
      pathTemplate: json['pathTemplate'] as String,
      method: json['method'] as String? ?? 'GET',
      bodyTemplate: json['bodyTemplate'] as String?,
      titleSelectorOrPath: json['titleSelectorOrPath'] as String?,
      descriptionSelectorOrPath:
          json['descriptionSelectorOrPath'] as String?,
      coverSelectorOrPath: json['coverSelectorOrPath'] as String?,
      coverAttribute: json['coverAttribute'] as String?,
      coverExtractionRegex: json['coverExtractionRegex'] as String?,
      galleryItemsSelectorOrPath:
          json['galleryItemsSelectorOrPath'] as String?,
      galleryUrlSelectorOrPath: json['galleryUrlSelectorOrPath'] as String?,
      galleryUrlAttribute: json['galleryUrlAttribute'] as String?,
      galleryUrlExtractionRegex: json['galleryUrlExtractionRegex'] as String?,
      streamItemsSelectorOrPath: json['streamItemsSelectorOrPath'] as String?,
      streamUrlSelectorOrPath: json['streamUrlSelectorOrPath'] as String?,
      streamUrlAttribute: json['streamUrlAttribute'] as String?,
      streamLabelSelectorOrPath:
          json['streamLabelSelectorOrPath'] as String?,
      streamTypeSelectorOrPath: json['streamTypeSelectorOrPath'] as String?,
      downloadItemsSelectorOrPath:
          json['downloadItemsSelectorOrPath'] as String?,
      downloadUrlSelectorOrPath:
          json['downloadUrlSelectorOrPath'] as String?,
      downloadUrlAttribute: json['downloadUrlAttribute'] as String?,
      downloadLabelSelectorOrPath:
          json['downloadLabelSelectorOrPath'] as String?,
      downloadTypeSelectorOrPath: json['downloadTypeSelectorOrPath'] as String?,
      galleryJumpPageSelectorOrPath: json['galleryJumpPageSelectorOrPath'] as String?,
      galleryJumpPageUrlAttribute: json['galleryJumpPageUrlAttribute'] as String?,
      galleryJumpPageImageSelectorOrPath: json['galleryJumpPageImageSelectorOrPath'] as String?,
      galleryJumpPageImageAttribute: json['galleryJumpPageImageAttribute'] as String?,
      folderChildrenSelectorOrPath: json['folderChildrenSelectorOrPath'] as String?,
      folderIdSelectorOrPath: json['folderIdSelectorOrPath'] as String?,
      tracksPathTemplate: json['tracksPathTemplate'] as String?,
    );
  }
}

class SourceFavoriteCategory {
  final String id;
  final String label;

  const SourceFavoriteCategory({
    required this.id,
    required this.label,
  });

  factory SourceFavoriteCategory.fromJson(Map<String, dynamic> json) {
    return SourceFavoriteCategory(
      id: json['id'] as String,
      label: json['label'] as String,
    );
  }
}

class SourceFavoritesConfig {
  const SourceFavoritesConfig({
    required this.responseType,
    required this.pathTemplate,
    required this.itemSelectorOrPath,
    this.nextPageSelectorOrPath,
    this.idSelectorOrPath,
    this.idExtractionRegex,
    this.titleSelectorOrPath,
    this.subtitleSelectorOrPath,
    this.coverSelectorOrPath,
    this.coverAttribute,
    this.coverExtractionRegex,
    this.tagsSelectorOrPath,
    this.linkSelector,
    this.linkAttribute,
    this.tagAttribute,
    this.categories,
    this.categoryParamKey,
    this.defaultCategoryId,
    this.coverImageSelectorOrPath,
    this.displayModes,
    this.forceDisplayMode,
    this.displayModeCookiePrefix,
  });

  final SourceResponseType responseType;
  final String pathTemplate;
  final String itemSelectorOrPath;
  final String? nextPageSelectorOrPath;
  final String? idSelectorOrPath;
  final String? idExtractionRegex;
  final String? titleSelectorOrPath;
  final String? subtitleSelectorOrPath;
  final String? coverSelectorOrPath;
  final String? coverAttribute;
  final String? coverExtractionRegex;
  final String? tagsSelectorOrPath;
  final String? linkSelector;
  final String? linkAttribute;
  final String? tagAttribute;
  final List<SourceFavoriteCategory>? categories;
  final String? categoryParamKey;
  final String? defaultCategoryId;
  final String? coverImageSelectorOrPath;
  final List<String>? displayModes;
  final String? forceDisplayMode;
  final String? displayModeCookiePrefix;

  factory SourceFavoritesConfig.fromJson(Map<String, dynamic> json) {
    return SourceFavoritesConfig(
      responseType: _responseTypeFromJson(
        json['responseType'] as String? ?? 'html',
      ),
      pathTemplate: json['pathTemplate'] as String,
      itemSelectorOrPath: json['itemSelectorOrPath'] as String,
      nextPageSelectorOrPath: json['nextPageSelectorOrPath'] as String?,
      idSelectorOrPath: json['idSelectorOrPath'] as String?,
      idExtractionRegex: json['idExtractionRegex'] as String?,
      titleSelectorOrPath: json['titleSelectorOrPath'] as String?,
      subtitleSelectorOrPath: json['subtitleSelectorOrPath'] as String?,
      coverSelectorOrPath: json['coverSelectorOrPath'] as String?,
      coverAttribute: json['coverAttribute'] as String?,
      coverExtractionRegex: json['coverExtractionRegex'] as String?,
      tagsSelectorOrPath: json['tagsSelectorOrPath'] as String?,
      linkSelector: json['linkSelector'] as String?,
      linkAttribute: json['linkAttribute'] as String?,
      tagAttribute: json['tagAttribute'] as String?,
      categories: (json['categories'] as List<dynamic>?)
          ?.map((e) => SourceFavoriteCategory.fromJson(e as Map<String, dynamic>))
          .toList(),
      categoryParamKey: json['categoryParamKey'] as String?,
      defaultCategoryId: json['defaultCategoryId'] as String?,
      coverImageSelectorOrPath: json['coverImageSelectorOrPath'] as String?,
      displayModes: (json['displayModes'] as List<dynamic>?)?.map((e) => '$e').toList(),
      forceDisplayMode: json['forceDisplayMode'] as String?,
      displayModeCookiePrefix: json['displayModeCookiePrefix'] as String?,
    );
  }
}

class SourceCloudflareConfig {
  const SourceCloudflareConfig({
    this.enabled = false,
    this.fallbackDomains = const [],
  });

  final bool enabled;
  final List<String> fallbackDomains;

  factory SourceCloudflareConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SourceCloudflareConfig();
    return SourceCloudflareConfig(
      enabled: json['enabled'] as bool? ?? false,
      fallbackDomains: (json['fallbackDomains'] as List<dynamic>? ?? const [])
          .map((e) => '$e')
          .toList(),
    );
  }
}

class SourceJsRenderConfig {
  const SourceJsRenderConfig({
    this.enabled = false,
    // CSS selector to wait for after page load before extracting content
    this.waitForSelector,
    // JavaScript function that should return true when page is ready
    this.waitForFunction,
    // Timeout for JS rendering
    this.timeoutSeconds = 30,
  });

  final bool enabled;
  final String? waitForSelector;
  final String? waitForFunction;
  final int timeoutSeconds;

  factory SourceJsRenderConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const SourceJsRenderConfig();
    return SourceJsRenderConfig(
      enabled: json['enabled'] as bool? ?? false,
      waitForSelector: json['waitForSelector'] as String?,
      waitForFunction: json['waitForFunction'] as String?,
      timeoutSeconds: json['timeoutSeconds'] as int? ?? 30,
    );
  }
}

class SourceConfig {
  const SourceConfig({
    required this.id,
    required this.name,
    required this.version,
    required this.baseUrl,
    required this.homepage,
    required this.description,
    required this.mediaTypes,
    required this.auth,
    required this.headers,
    required this.downloadEnabled,
    required this.longPressSaveImageEnabled,
    required this.search,
    required this.resolve,
    this.favorites,
    this.notes = '',
    this.detailLayout,
    this.detailMapping,
    this.cloudflare = const SourceCloudflareConfig(),
    this.jsRender = const SourceJsRenderConfig(),
    this.homepageKeyword,
  });

  final String id;
  final String name;
  final int version;
  final String baseUrl;
  final String homepage;
  final String description;
  final List<MediaType> mediaTypes;
  final SourceAuthConfig auth;
  final Map<String, String> headers;
  final bool downloadEnabled;
  final bool longPressSaveImageEnabled;
  final SourceSearchConfig search;
  final SourceResolveConfig resolve;
  final SourceFavoritesConfig? favorites;
  final String notes;
  final DetailLayoutConfig? detailLayout;
  final DetailMappingConfig? detailMapping;
  final SourceCloudflareConfig cloudflare;
  final SourceJsRenderConfig jsRender;
  final String? homepageKeyword;  // Default keyword for homepage recommendations

  factory SourceConfig.fromJson(Map<String, dynamic> json) {
    return SourceConfig(
      id: json['id'] as String,
      name: json['name'] as String,
      version: json['version'] as int? ?? 1,
      baseUrl: json['baseUrl'] as String,
      homepage: json['homepage'] as String? ?? json['baseUrl'] as String,
      description: json['description'] as String? ?? '',
      mediaTypes: _mediaTypesFromJson(
        json['mediaTypes'] as List<dynamic>? ?? const [],
      ),
      auth: SourceAuthConfig.fromJson(
        json['auth'] as Map<String, dynamic>? ?? const <String, dynamic>{},
      ),
      headers: (json['headers'] as Map<String, dynamic>? ??
              const <String, dynamic>{})
          .map((key, value) => MapEntry('$key', '$value')),
      downloadEnabled: json['downloadEnabled'] as bool? ?? false,
      longPressSaveImageEnabled:
          json['longPressSaveImageEnabled'] as bool? ?? false,
      search: SourceSearchConfig.fromJson(
        json['search'] as Map<String, dynamic>,
      ),
      resolve: SourceResolveConfig.fromJson(
        json['resolve'] as Map<String, dynamic>,
      ),
      favorites: json['favorites'] != null
          ? SourceFavoritesConfig.fromJson(json['favorites'] as Map<String, dynamic>)
          : null,
      notes: json['notes'] as String? ?? '',
      detailLayout: json['detailLayout'] != null
          ? DetailLayoutConfig.fromJson(json['detailLayout'] as Map<String, dynamic>)
          : null,
      detailMapping: json['detailMapping'] != null
          ? DetailMappingConfig.fromJson(json['detailMapping'] as Map<String, dynamic>)
          : null,
      cloudflare: SourceCloudflareConfig.fromJson(
        json['cloudflare'] as Map<String, dynamic>?,
      ),
      jsRender: SourceJsRenderConfig.fromJson(
        json['jsRender'] as Map<String, dynamic>?,
      ),
      homepageKeyword: json['homepageKeyword'] as String?,
    );
  }
}
