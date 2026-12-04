import 'dart:io';
import 'dart:typed_data';

Float32List toF32(Uint8List pcm) {
  final f32 = Float32List(pcm.length ~/ 2);
  for (var i = 0; i + 1 < pcm.length; i += 2) {
    final v = (pcm[i] & 0xFF) | ((pcm[i + 1] & 0xFF) << 8);
    final s = v >= 32768 ? v - 65536 : v;
    f32[i ~/ 2] = s / 32768.0;
  }
  return f32;
}

double rms(Uint8List chunk) {
  if (chunk.length < 2) return 0;
  var sum = 0.0;
  var n = 0;
  for (var i = 0; i + 1 < chunk.length; i += 2) {
    final v = chunk[i] | (chunk[i + 1] << 8);
    final s = v >= 32768 ? v - 65536 : v;
    final c = s / 32768.0;
    sum += c * c;
    n++;
  }
  if (n == 0) return 0;
  return sqrt(sum / n);
}

double sqrt(double v) {
  if (v <= 0) return 0;
  var x = v;
  double y = 0;
  for (var i = 0; i < 40; i++) {
    y = 0.5 * (x + v / x);
    if ((y - x).abs() < 1e-12) break;
    x = y;
  }
  return x;
}

String writeWavFile(Float32List samples, int sampleRate) {
  final d = Directory.systemTemp.path;
  final sep = Platform.pathSeparator;
  final t = DateTime.now().microsecondsSinceEpoch;
  final path = '$d${sep}aura_asr$t.wav';
  final dataLen = samples.length * 2;
  final header = <int>[
    0x52, 0x49, 0x46, 0x46,
    (dataLen + 36) & 0xFF,
    ((dataLen + 36) >> 8) & 0xFF,
    ((dataLen + 36) >> 16) & 0xFF,
    ((dataLen + 36) >> 24) & 0xFF,
    0x57, 0x41, 0x56, 0x45,
    0x66, 0x6D, 0x74, 0x20,
    16, 0, 0, 0,
    1, 0,
    1, 0,
    sampleRate & 0xFF,
    (sampleRate >> 8) & 0xFF,
    (sampleRate >> 16) & 0xFF,
    (sampleRate >> 24) & 0xFF,
    (sampleRate * 2) & 0xFF,
    ((sampleRate * 2) >> 8) & 0xFF,
    ((sampleRate * 2) >> 16) & 0xFF,
    ((sampleRate * 2) >> 24) & 0xFF,
    2, 0,
    16, 0,
    0x64, 0x61, 0x74, 0x61,
    dataLen & 0xFF,
    (dataLen >> 8) & 0xFF,
    (dataLen >> 16) & 0xFF,
    (dataLen >> 24) & 0xFF,
  ];
  final pcm = BytesBuilder();
  for (final s in samples) {
    final v = (s.clamp(-1.0, 1.0) * 32767).round();
    pcm.add([v & 0xFF, (v >> 8) & 0xFF]);
  }
  final all = BytesBuilder();
  all.add(header);
  all.add(pcm.takeBytes());
  File(path).writeAsBytesSync(all.toBytes());
  return path;
}