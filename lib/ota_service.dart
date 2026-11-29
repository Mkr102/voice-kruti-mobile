import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class MobileUpdateInfo {
  final String versionName;
  final int versionCode;
  final String apkUrl;
  final String releaseNotes;
  final bool forceUpdate;

  const MobileUpdateInfo({
    required this.versionName,
    required this.versionCode,
    required this.apkUrl,
    required this.releaseNotes,
    required this.forceUpdate,
  });
}

class OtaService {
  static final SupabaseClient _db = Supabase.instance.client;

  Future<MobileUpdateInfo?> checkForUpdate({String? manifestUrl}) async {
    try {
      final rows = await _db
          .from('app_releases')
          .select()
          .order('id', ascending: false)
          .limit(1);

      if (rows.isEmpty) return null;

      final latest = rows.first;
      final int latestCode = int.tryParse('${latest['version_code'] ?? 0}') ?? 0;
      final String latestName = (latest['version_name'] ?? '').toString();
      final String apkUrl = (latest['apk_url'] ?? '').toString().trim();
      final String notes = (latest['release_notes'] ?? '').toString().trim();
      final bool forceUpdate = latest['force_update'] == true;

      final info = await PackageInfo.fromPlatform();
      final int currentCode = int.tryParse(info.buildNumber) ?? 0;

      if (latestCode > currentCode && apkUrl.isNotEmpty) {
        return MobileUpdateInfo(
          versionName: latestName,
          versionCode: latestCode,
          apkUrl: apkUrl,
          releaseNotes: notes,
          forceUpdate: forceUpdate,
        );
      }
      return null;
    } catch (e) {
      debugPrint('checkForUpdate error: $e');
      return null;
    }
  }

  Future<File?> downloadAndVerifyApk(
    MobileUpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    try {
      final uri = Uri.parse(info.apkUrl);
      final request = http.Request('GET', uri);
      final response = await http.Client().send(request);

      if (response.statusCode != 200) {
        throw Exception('Download failed: ${response.statusCode}');
      }

      final totalBytes = response.contentLength ?? 0;
      int receivedBytes = 0;

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/voice-kruti-${info.versionName}.apk');
      final sink = file.openWrite();

      await for (final chunk in response.stream) {
        receivedBytes += chunk.length;
        sink.add(chunk);
        if (onProgress != null && totalBytes > 0) {
          onProgress(receivedBytes / totalBytes);
        }
      }

      await sink.flush();
      await sink.close();

      if (await file.exists() && await file.length() > 0) {
        await OpenFilex.open(file.path);
        return file;
      }
      return null;
    } catch (e) {
      debugPrint('downloadAndVerifyApk error: $e');
      final uri = Uri.parse(info.apkUrl);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return null;
    }
  }

  static Future<void> checkAppStateAndUpdate(BuildContext context) async {
    try {
      final statusRows = await _db
          .from('app_status')
          .select()
          .order('id', ascending: false)
          .limit(1);

      if (statusRows.isNotEmpty && context.mounted) {
        final status = statusRows.first;
        final bool maintenanceMode = status['maintenance_mode'] == true;
        final String notice =
            (status['notice_message'] ?? '').toString().trim();

        if (maintenanceMode) {
          await showDialog(
            context: context,
            barrierDismissible: false,
            builder: (_) => AlertDialog(
              title: const Text('Maintenance Mode'),
              content: Text(
                notice.isNotEmpty
                    ? notice
                    : 'App abhi maintenance mein hai. Kripya thodi der baad try karein.',
              ),
            ),
          );
          return;
        }

        if (notice.isNotEmpty && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(notice)),
          );
        }
      }

      final service = OtaService();
      final update = await service.checkForUpdate();
      if (update == null || !context.mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: !update.forceUpdate,
        builder: (ctx) => PopScope(
          canPop: !update.forceUpdate,
          child: AlertDialog(
            title: Text('Naya Update Available (${update.versionName})'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (update.releaseNotes.isNotEmpty) ...[
                    const Text(
                      "What's New:",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Text(update.releaseNotes),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    update.forceUpdate
                        ? 'Yeh update zaroori hai. Aage badhne ke liye download karein.'
                        : 'Kya aap naya version download karna chahte hain?',
                  ),
                ],
              ),
            ),
            actions: [
              if (!update.forceUpdate)
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Baad Mein'),
                ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await service.downloadAndVerifyApk(update);
                },
                child: const Text('Download APK'),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      debugPrint('OTA check error: $e');
    }
  }

  static Future<bool> submitBugReport({
    required String title,
    required String description,
  }) async {
    try {
      await _db.from('bug_reports').insert({
        'title': title.trim(),
        'description': description.trim(),
        'status': 'open',
      });
      return true;
    } catch (e) {
      debugPrint('Bug report error: $e');
      return false;
    }
  }
}
