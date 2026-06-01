// Generator logo "Kasir by MarchDev": struk putih di atas kotak membulat teal.
// Jalankan: dart run tool/generate_icon.dart
import 'dart:io';
import 'dart:math';
import 'package:image/image.dart' as img;

const int S = 1024;
final primary = img.ColorRgb8(0, 191, 165);
final primaryDark = img.ColorRgb8(0, 142, 118);
final white = img.ColorRgb8(255, 255, 255);
final gray = img.ColorRgb8(176, 190, 197);
final grayLight = img.ColorRgb8(207, 216, 220);
final accent = img.ColorRgb8(255, 110, 110);

bool _insideRounded(int x, int y, int w, int h, int r) {
  final nx = x < r ? r - x : (x > w - 1 - r ? x - (w - 1 - r) : 0);
  final ny = y < r ? r - y : (y > h - 1 - r ? y - (h - 1 - r) : 0);
  return nx * nx + ny * ny <= r * r;
}

img.Image _build() {
  final im = img.Image(width: S, height: S, numChannels: 4);
  img.fill(im, color: img.ColorRgba8(0, 0, 0, 0));

  // Background: kotak membulat dengan gradient diagonal teal.
  const r = 210;
  for (var y = 0; y < S; y++) {
    for (var x = 0; x < S; x++) {
      if (!_insideRounded(x, y, S, S, r)) continue;
      final t = (x + y) / (2 * (S - 1));
      im.setPixelRgba(
        x,
        y,
        (primary.r + (primaryDark.r - primary.r) * t).round(),
        (primary.g + (primaryDark.g - primary.g) * t).round(),
        (primary.b + (primaryDark.b - primary.b) * t).round(),
        255,
      );
    }
  }

  // Badan struk (putih).
  const left = 360, right = 664, top = 250, bottomFlat = 720;
  img.fillRect(im,
      x1: left, y1: top, x2: right, y2: bottomFlat, color: white, radius: 26);

  // Gigi zigzag bawah (kesan struk sobek).
  const teeth = 6;
  final tw = (right - left) / teeth;
  for (var i = 0; i < teeth; i++) {
    final x0 = left + i * tw;
    img.fillPolygon(im, vertices: [
      img.Point(x0, bottomFlat - 4),
      img.Point(x0 + tw, bottomFlat - 4),
      img.Point(x0 + tw / 2, bottomFlat + 36),
    ], color: white);
  }

  // Header struk (bar teal) + baris isi (abu) + total (coral).
  img.fillRect(im, x1: 398, y1: 300, x2: 626, y2: 344, color: primary, radius: 12);
  img.fillRect(im, x1: 398, y1: 392, x2: 626, y2: 412, color: gray, radius: 8);
  img.fillRect(im, x1: 398, y1: 442, x2: 626, y2: 462, color: gray, radius: 8);
  img.fillRect(im, x1: 398, y1: 492, x2: 560, y2: 512, color: grayLight, radius: 8);
  img.fillRect(im, x1: 398, y1: 560, x2: 524, y2: 600, color: accent, radius: 10);

  return im;
}

void main() {
  final master = _build();

  // Master untuk reuse.
  File('assets/icons/logo.png').writeAsBytesSync(img.encodePng(master));

  // Launcher icon per densitas Android.
  const sizes = {
    'mdpi': 48,
    'hdpi': 72,
    'xhdpi': 96,
    'xxhdpi': 144,
    'xxxhdpi': 192,
  };
  sizes.forEach((dpi, px) {
    final resized = img.copyResize(master,
        width: px, height: px, interpolation: img.Interpolation.cubic);
    final dir = 'android/app/src/main/res/mipmap-$dpi';
    Directory(dir).createSync(recursive: true);
    File('$dir/ic_launcher.png').writeAsBytesSync(img.encodePng(resized));
  });

  // ignore: avoid_print
  print('Logo generated: assets/icons/logo.png + ${sizes.length} mipmaps');
}
