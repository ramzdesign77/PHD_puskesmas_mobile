/// Canonical labels and normalization for report categories from the API.
abstract final class ReportCategory {
  static String label(
    String? value, {
    String fallback = 'Kategori belum tersedia',
  }) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty || raw == '-') return fallback;

    final normalized = raw.toLowerCase().replaceAll(' ', '_');
    return switch (normalized) {
      'air_masalah' => 'Masalah Air Bersih',
      'air_sumur_keruh_berbau' => 'Air Sumur Keruh / Berbau',
      'sanitasi_lingkungan' => 'Sanitasi Lingkungan',
      'sarang_nyamuk_dbd' => 'Sarang Nyamuk / DBD',
      'jamban_limbah_stbm' => 'Masalah Jamban & Limbah (STBM)',
      'tumpukan_sampah' => 'Tumpukan Sampah',
      _ => raw.replaceAll('_', ' ').replaceAll(RegExp(r'\s+'), ' ').trim(),
    };
  }
}
