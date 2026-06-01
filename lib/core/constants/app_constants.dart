/// Konstanta global aplikasi.
class AppConstants {
  AppConstants._();

  static const String appName = 'Kasir by MarchDev';
  static const String appShortName = 'Kasir by MarchDev';
  static const String appVersion = '0.2.0';
  static const String appTagline =
      'Kasir offline untuk retail, warung makan & resto';

  static const String buildBy = 'MarchDev';
  static const String buildByTagline = 'Build by MarchDev';
  static const String instagramHandle = '@marchdev_';
  static const String instagramUrl = 'https://instagram.com/marchdev_';
  static const String websiteUrl = 'https://marchdev.net';

  static const String dbFileName = 'kasir_by_marchdev.db';
  static const int dbVersion = 2;

  static const String defaultLocale = 'id_ID';
  static const String currencyCode = 'IDR';
  static const String currencySymbol = 'Rp';

  static const int pinMinLength = 4;
  static const int pinMaxLength = 6;
  static const String defaultAdminPin = '123456';

  static const int defaultPageSize = 50;

  static const int receiptWidth58 = 32;
  static const int receiptWidth80 = 48;

  static const Duration idleTimeout = Duration(minutes: 15);

  static const int productImageSize = 256;
  static const int productImageQuality = 85;

  static const String modeRetail = 'retail';
  static const String modeResto = 'resto';
  static const String modeHybrid = 'hybrid';
}
