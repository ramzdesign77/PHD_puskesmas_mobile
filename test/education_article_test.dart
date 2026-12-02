import 'package:flutter_test/flutter_test.dart';
import 'package:klinik_sanitasi_mobile/models/education_article.dart';

void main() {
  group('EducationArticle.fromJson', () {
    final apiBaseUri = Uri.parse('https://sanitasi.example/api/');

    test('preserves an absolute image URL from the API', () {
      final article = EducationArticle.fromJson({
        'id': 1,
        'title': 'Air bersih',
        'category': 'Air & Sanitasi',
        'excerpt': 'Panduan air bersih.',
        'content': 'Informasi lengkap tentang air bersih.',
        'image': 'https://cdn.example/images/air.jpg',
      }, apiBaseUri);

      expect(article.imageUrl, 'https://cdn.example/images/air.jpg');
    });

    test('prioritizes image_url over fallback image fields', () {
      final article = EducationArticle.fromJson({
        'id': 11,
        'title': 'Artikel',
        'category': 'PHBS',
        'content': 'Konten.',
        'image_url': 'https://cdn.example/preferred.jpg',
        'image': 'https://cdn.example/fallback.jpg',
      }, apiBaseUri);

      expect(article.imageUrl, 'https://cdn.example/preferred.jpg');
    });

    test('encodes spaces in absolute image URLs', () {
      final article = EducationArticle.fromJson({
        'id': 8,
        'title': 'Air bersih',
        'category': 'Air',
        'content': 'Konten.',
        'image_url': 'https://cdn.example/images/air bersih.jpg',
      }, apiBaseUri);

      expect(article.imageUrl, 'https://cdn.example/images/air%20bersih.jpg');
    });

    test('uses the API host for absolute loopback storage URLs', () {
      final article = EducationArticle.fromJson({
        'id': 5,
        'title': 'Gambar lokal',
        'category': 'PHBS',
        'excerpt': 'Artikel.',
        'content': 'Informasi lengkap untuk pengujian URL gambar.',
        'image': 'http://localhost:8000/storage/educations/gambar.jpg',
      }, Uri.parse('http://192.168.1.10:8000/api/'));

      expect(
        article.imageUrl,
        'http://192.168.1.10:8000/storage/educations/gambar.jpg',
      );
    });

    test('resolves a Laravel storage path outside the API prefix', () {
      final article = EducationArticle.fromJson({
        'id': '2',
        'title': 'Sanitasi',
        'category': 'PHBS',
        'content': 'Informasi lengkap tentang sanitasi.',
        'image': 'educations/sanitasi.jpg',
      }, apiBaseUri);

      expect(
        article.imageUrl,
        'https://sanitasi.example/storage/educations/sanitasi.jpg',
      );
      expect(article.id, '2');
      expect(article.excerpt, article.content);
    });

    test('preserves custom string article IDs and falls back to slug', () {
      final article = EducationArticle.fromJson({
        'id_edukasi': 'EDU-ABC-01',
        'id': 42,
        'slug': 'panduan-air-bersih',
        'title': 'Air bersih',
        'category': 'PHBS',
        'content': 'Konten.',
      }, apiBaseUri);
      final articleWithoutId = EducationArticle.fromJson({
        'slug': 'sanitasi-sehat',
        'title': 'Sanitasi',
        'category': 'PHBS',
        'content': 'Konten.',
      }, apiBaseUri);

      expect(article.id, 'EDU-ABC-01');
      expect(article.slug, 'panduan-air-bersih');
      expect(articleWithoutId.id, 'sanitasi-sehat');
      expect(articleWithoutId.slug, 'sanitasi-sehat');
    });

    test('normalizes numeric IDs and dynamic text fields without throwing', () {
      final article = EducationArticle(
        id: 0,
        title: 'Artikel',
        category: 'PHBS',
        excerpt: 'Ringkasan',
        content: 'Konten',
      );
      final parsed = EducationArticle.fromJson({
        'id_edukasi': 0,
        'slug': 12,
        'title': 0,
        'category': 4,
        'excerpt': 7,
        'content': 9,
      }, apiBaseUri);

      expect(article.id, '0');
      expect(parsed.id, '0');
      expect(parsed.slug, '12');
      expect(parsed.title, '0');
      expect(parsed.category, '4');
      expect(parsed.excerpt, '7');
      expect(parsed.content, '9');
    });

    test('keeps an existing storage path and returns null for no image', () {
      final article = EducationArticle.fromJson({
        'id': 3,
        'title': 'Pengelolaan sampah',
        'category': 'PHBS',
        'excerpt': 'Artikel.',
        'content': 'Informasi lengkap tentang pengelolaan sampah.',
        'image': '/storage/educations/sampah.jpg',
      }, apiBaseUri);
      final articleWithoutImage = EducationArticle.fromJson({
        'id': 4,
        'title': 'Artikel tanpa gambar',
        'category': 'PHBS',
        'excerpt': 'Artikel.',
        'content': 'Informasi lengkap tanpa gambar.',
      }, apiBaseUri);

      expect(
        article.imageUrl,
        'https://sanitasi.example/storage/educations/sampah.jpg',
      );
      expect(articleWithoutImage.imageUrl, isNull);
    });

    test('normalizes api and repeated storage prefixes in relative paths', () {
      final article = EducationArticle.fromJson({
        'id': 9,
        'title': 'Artikel',
        'category': 'PHBS',
        'content': 'Konten.',
        'gambar_url': '/api/storage/storage/edukasi/foto saya.jpg',
      }, apiBaseUri);

      expect(
        article.imageUrl,
        'https://sanitasi.example/storage/edukasi/foto%20saya.jpg',
      );
    });

    test('reads supported backend image field names', () {
      for (final field in ['gambar_url', 'gambar', 'thumbnail']) {
        final article = EducationArticle.fromJson({
          'id': 10,
          'title': 'Artikel',
          'category': 'PHBS',
          'content': 'Konten.',
          'image_url': '',
          field: 'edukasi/$field.jpg',
        }, apiBaseUri);

        expect(
          article.imageUrl,
          'https://sanitasi.example/storage/edukasi/$field.jpg',
        );
      }
    });
  });
}
