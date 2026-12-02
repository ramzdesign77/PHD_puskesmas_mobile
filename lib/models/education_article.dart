class EducationArticle {
  const EducationArticle({
    required this.id,
    required this.title,
    required this.category,
    required this.excerpt,
    required this.content,
    this.image,
    this.apiBaseUri,
  });

  final int id;
  final String title;
  final String category;
  final String excerpt;
  final String content;
  final String? image;
  final Uri? apiBaseUri;

  String? get imageUrl => _resolveImageUrl(image, apiBaseUri);

  EducationArticle copyWith({
    int? id,
    String? title,
    String? category,
    String? excerpt,
    String? content,
    String? image,
    Uri? apiBaseUri,
  }) => EducationArticle(
    id: id ?? this.id,
    title: title ?? this.title,
    category: category ?? this.category,
    excerpt: excerpt ?? this.excerpt,
    content: content ?? this.content,
    image: image ?? this.image,
    apiBaseUri: apiBaseUri ?? this.apiBaseUri,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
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
      id: _parseId(json['id']),
      title: _stringValue(json['title']),
      category: _stringValue(json['category']),
      excerpt: excerpt.isEmpty ? content : excerpt,
      content: content,
      image: _nullableString(json['image'] ?? json['image_url']),
      apiBaseUri: apiBaseUri,
    );
  }

  static String? _resolveImageUrl(String? rawImage, Uri? apiBaseUri) {
    if (rawImage == null || rawImage.trim().isEmpty) return null;

    final value = rawImage.trim();
    final parsed = Uri.tryParse(value);
    if (parsed != null &&
        (parsed.scheme == 'http' || parsed.scheme == 'https')) {
      if (apiBaseUri != null && _isLoopback(parsed.host)) {
        return apiBaseUri
            .replace(
              path: parsed.path,
              query: parsed.hasQuery ? parsed.query : null,
              fragment: parsed.hasFragment ? parsed.fragment : null,
            )
            .toString();
      }
      return parsed.toString();
    }

    if (apiBaseUri == null) return null;
    final path = value.startsWith('/')
        ? value
        : '/storage/${value.startsWith('storage/') ? value.substring(8) : value}';
    return apiBaseUri.replace(path: path).toString();
  }

  static bool _isLoopback(String host) =>
      host.toLowerCase() == 'localhost' || host == '127.0.0.1' || host == '::1';

  static String _stringValue(Object? value) => value?.toString() ?? '';

  static String? _nullableString(Object? value) =>
      value is String && value.trim().isNotEmpty ? value.trim() : null;

  static int _parseId(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}
