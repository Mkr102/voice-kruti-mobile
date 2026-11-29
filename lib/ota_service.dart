import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

class OtaService {
  static final SupabaseClient _db = Supabase.instance.client;

  static Future<void> checkAppStateAndUpdate(BuildContext context) async {
    try {
      // 1. Live Notice & Maintenance check
      final statusRows = await _db
          .from('app_status')
          .select()
          .order('id', ascending: false)
          .limit(1);

      if (statusRows.isNotEmpty && context.mounted) {
        final status = statusRows.first;
        final bool maintenanceMode = status['maintenance_mode'] == true;
        final String notice = (status['notice_message'] ?? '').toString().trim();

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

      // 2. Latest OTA Release check
      final releaseRows = await _db
          .from('app_releases')
          .select()
          .order('id', ascending: false)
          .limit(1);

      if (releaseRows.isEmpty || !context.mounted) return;

      final latest = releaseRows.first;
      final int latestCode = int.tryParse('${latest['version_code'] ?? 0}') ?? 0;
      final String latestName = (latest['version_name'] ?? '').toString();
      final String apkUrl = (latest['apk_url'] ?? '').toString().trim();
      final String notes = (latest['release_notes'] ?? '').toString().trim();
      final bool forceUpdate = latest['force_update'] == true;

      final packageInfo = await PackageInfo.fromPlatform();
      final int currentCode = int.tryParse(packageInfo.buildNumber) ?? 0;

      if (latestCode > currentCode && apkUrl.isNotEmpty && context.mounted) {
        await showDialog(
          context: context,
          barrierDismissible: !forceUpdate,
          builder: (ctx) => PopScope(
            canPop: !forceUpdate,
            child: AlertDialog(
              title: Text('Naya Update Available ($latestName)'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (notes.isNotEmpty) ...[
                      const Text(
                        "What's New:",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(notes),
                      const SizedBox(height: 12),
                    ],
                    Text(
                      forceUpdate
                          ? 'Yeh update zaroori hai. Aage badhne ke liye download karein.'
                          : 'Kya aap naya version download karna chahte hain?',
                    ),
                  ],
                ),
              ),
              actions: [
                if (!forceUpdate)
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Baad Mein'),
                  ),
                ElevatedButton(
                  onPressed: () async {
                    final uri = Uri.parse(apkUrl);
                    if (await canLaunchUrl(uri)) {
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    }
                  },
                  child: const Text('Download APK'),
                ),
              ],
            ),
          ),
        );
      }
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
