import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class MobileUpdateInfo {
  final bool available;
  final String latestVersion;
  final int latestVersionCode;
  final String downloadUrl;
  final String sha256;
  final bool mandatory;
  final List<String> changelog;

  MobileUpdateInfo({
    required this.available,
    required this.latestVersion,
    required this.latestVersionCode,
    required this.downloadUrl,
    required this.sha256,
    required this.mandatory,
    required this.changelog,
  });
}

class OtaService {
  final String manifestUrl;
  final int currentVersionCode;

  OtaService({
    required this.manifestUrl,
    required this.currentVersionCode,
  });

  Future<MobileUpdateInfo?> checkForUpdate() async {
    final res = await http
        .get(Uri.parse(manifestUrl), headers: {'Cache-Control': 'no-cache'})
        .timeout(const Duration(seconds: 8));

    if (res.statusCode != 200) return null;

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final mobile = (data['mobile'] as Map<String, dynamic>?);
    if (mobile == null) return null;

    final remoteCode = (mobile['version_code'] as num?)?.toInt() ?? 0;
    final changelogRaw = (mobile['changelog'] as List<dynamic>?) ?? [];

    return MobileUpdateInfo(
      available: remoteCode > currentVersionCode,
      latestVersion: (mobile['version'] ?? '').toString(),
      latestVersionCode: remoteCode,
      downloadUrl: (mobile['download_url'] ?? '').toString(),
      sha256: (mobile['sha256'] ?? '').toString().trim().toLowerCase(),
      mandatory: mobile['mandatory'] == true,
      changelog: changelogRaw.map((e) => e.toString()).toList(),
    );
  }

  Future<File> downloadAndVerifyApk(
    MobileUpdateInfo info, {
    void Function(int percent)? onProgress,
  }) async {
    final request = http.Request('GET', Uri.parse(info.downloadUrl));
    final response = await request.send();
    final total = response.contentLength ?? 0;

    final tempDir = await getTemporaryDirectory();
    final apkFile = File('${tempDir.path}/VoiceKrutiMobile-${info.latestVersion}.apk');
    final sink = apkFile.openWrite();

    int received = 0;
    await for (final chunk in response.stream) {
      received += chunk.length;
      sink.add(chunk);
      if (total > 0 && onProgress != null) {
        onProgress(((received / total) * 100).round());
      }
    }
    await sink.flush();
    await sink.close();

    if (info.sha256.isNotEmpty) {
      final bytes = await apkFile.readAsBytes();
      final actualHash = sha256.convert(bytes).toString().toLowerCase();
      if (actualHash != info.sha256) {
        await apkFile.delete();
        throw Exception('APK SHA-256 verification failed.');
      }
    }

    return apkFile;
  }
}
