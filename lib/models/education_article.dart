import '../constants/app_config.dart';

class EducationArticle {
  EducationArticle({
    required Object? id,
    required this.title,
    required this.category,
    required this.excerpt,
    required this.content,
    this.slug = '',
    this.image,
    this.apiBaseUri,
  }) : id = id?.toString() ?? '';

  final String id;
  final String slug;
  final String title;
  final String category;
  final String excerpt;
  final String content;
  final String? image;
  final Uri? apiBaseUri;

  String? get imageUrl => _resolveImageUrl(image, apiBaseUri);

  EducationArticle copyWith({
    String? id,
    String? slug,
    String? title,
    String? category,
    String? excerpt,
    String? content,
    String? image,
    Uri? apiBaseUri,
  }) => EducationArticle(
    id: id ?? this.id,
    slug: slug ?? this.slug,
    title: title ?? this.title,
    category: category ?? this.category,
    excerpt: excerpt ?? this.excerpt,
    content: content ?? this.content,
    image: image ?? this.image,
    apiBaseUri: apiBaseUri ?? this.apiBaseUri,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    if (slug.isNotEmpty) 'slug': slug,
    'title': title,
    'category': category,
    'excerpt': excerpt,
    'content': content,
    'image': image,
  };

  factory EducationArticle.fromJson(
    Map<String, dynamic> json, [
    Uri? apiBaseUri,
  ]) {
    final content = _stringValue(json['content'] ?? json['description']);
    final excerpt = _stringValue(json['excerpt']);

    return EducationArticle(
      id: _stringValue(json['id_edukasi'] ?? json['id'] ?? json['slug'] ?? ''),
      slug: _stringValue(json['slug']),
      title: _stringValue(json['title']),
      category: _stringValue(json['category']),
      excerpt: excerpt.isEmpty ? content : excerpt,
      content: content,
      image: _firstImage(json),
      apiBaseUri: apiBaseUri,
    );
  }

  static String? _resolveImageUrl(String? rawImage, Uri? apiBaseUri) {
    if (rawImage == null || rawImage.trim().isEmpty) return null;

    final value = rawImage.trim().replaceAll(r'\', '/');
    final parsed = Uri.tryParse(value);
    final origin = _originFrom(apiBaseUri);
    if (parsed != null &&
        (parsed.scheme == 'http' || parsed.scheme == 'https')) {
      if (_isLoopback(parsed.host) && origin != null) {
        return _replaceOrigin(parsed, origin).toString();
      }
      return _withoutApiStoragePrefix(parsed).toString();
    }

    if (origin == null || parsed == null) return null;

    final cleanPath = parsed.path
        .replaceFirst(RegExp(r'^/+'), '')
        .replaceFirst(RegExp(r'^(?:api/)+', caseSensitive: false), '')
        .replaceFirst(RegExp(r'^(?:storage/)+', caseSensitive: false), '');
    if (cleanPath.isEmpty) return null;

    return origin
        .replace(
          path: '/storage/$cleanPath',
          query: parsed.hasQuery ? parsed.query : null,
          fragment: parsed.hasFragment ? parsed.fragment : null,
        )
        .toString();
  }

  static Uri? _originFrom(Uri? apiBaseUri) {
    final base = apiBaseUri ?? Uri.tryParse(AppConfig.apiBaseUrl);
    if (base == null || base.host.isEmpty) return null;
    return base.replace(path: '', query: null, fragment: null);
  }

  static Uri _replaceOrigin(Uri uri, Uri origin) {
    final normalizedPath = _normalizeStoragePath(uri.path);
    return Uri(
      scheme: origin.scheme,
      userInfo: origin.userInfo,
      host: origin.host,
      port: origin.hasPort ? origin.port : null,
      path: normalizedPath,
      query: uri.hasQuery ? uri.query : null,
      fragment: uri.hasFragment ? uri.fragment : null,
    );
  }

  static Uri _withoutApiStoragePrefix(Uri uri) {
    final path = uri.path.replaceFirst(
      RegExp(r'^/api(?=/storage(?:/|$))', caseSensitive: false),
      '',
    );
    return uri.replace(path: _normalizeStoragePath(path));
  }

  static String _normalizeStoragePath(String path) {
    var normalized = path.replaceAll(r'\', '/');
    normalized = normalized.replaceFirst(
      RegExp(r'^/api(?=/storage(?:/|$))', caseSensitive: false),
      '',
    );
    return normalized.replaceFirst(
      RegExp(r'^(/storage)(?:/storage)+', caseSensitive: false),
      r'$1',
    );
  }

  static bool _isLoopback(String host) =>
      host.toLowerCase() == 'localhost' || host == '127.0.0.1' || host == '::1';

  static String _stringValue(Object? value) => value?.toString() ?? '';

  static String? _nullableString(Object? value) {
    final stringValue = value?.toString().trim();
    return stringValue == null || stringValue.isEmpty ? null : stringValue;
  }

  static String? _firstImage(Map<String, dynamic> json) {
    for (final key in [
      'image_url',
      'gambar_url',
      'image',
      'gambar',
      'thumbnail',
    ]) {
      final image = _nullableString(json[key]);
      if (image != null) return image;
    }
    return null;
  }
}
