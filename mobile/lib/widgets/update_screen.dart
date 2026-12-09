import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../config.dart';
import '../state/session.dart';

Future<void> _openStore(BuildContext context, String? url) async {
  if (url == null) return;
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('افتح الرابط: $url')));
  }
}

/// Shown instead of the whole app while this build is older than the minimum required.
class UpdateRequiredScreen extends StatelessWidget {
  const UpdateRequiredScreen({super.key, required this.info});
  final Map<String, dynamic> info;

  @override
  Widget build(BuildContext context) {
    final s = context.read<Session>();
    final url = s.storeUrl(info);
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: AppColors.deep,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Image.asset('assets/logo_on_dark.png', height: 150, errorBuilder: (_, _, _) => const SizedBox()),
                const SizedBox(height: 24),
                const Icon(Icons.system_update, size: 56, color: AppColors.accent),
                const SizedBox(height: 16),
                const Text('يلزم تحديث التطبيق',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(info['message'] as String? ?? 'يتوفر إصدار جديد من التطبيق. حدّث التطبيق للمتابعة.',
                    textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFFE9E2D2), fontSize: 16, height: 1.6)),
                const SizedBox(height: 28),
                if (url != null)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _openStore(context, url),
                      icon: const Icon(Icons.open_in_new),
                      label: Text(url.contains('play.google') ? 'التحديث من Google Play'
                          : url.contains('apple.com') ? 'التحديث من App Store' : 'تحميل الإصدار الجديد'),
                    ),
                  )
                else
                  const Text('حدّث التطبيق من متجر التطبيقات في هاتفك.', style: TextStyle(color: Colors.white70)),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () => s.checkVersion(),
                  child: const Text('حدّثته؟ إعادة المحاولة', style: TextStyle(color: AppColors.accent)),
                ),
                const SizedBox(height: 8),
                Text('الإصدار الحالي $appBuild · المطلوب ${info['min_build']} أو أحدث',
                    style: const TextStyle(color: Colors.white38, fontSize: 12)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// The optional prompt when a newer build exists; shown once per app start.
Future<void> offerUpdate(BuildContext context) async {
  final s = context.read<Session>();
  final info = s.updateAvailable;
  if (info == null) return;
  s.updateAvailable = null;
  final url = s.storeUrl(info);
  if (url == null) return;
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('تحديث متوفر'),
      content: const Text('يتوفر إصدار أحدث من التطبيق فيه تحسينات وإصلاحات.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('لاحقاً')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('تحديث')),
      ],
    ),
  );
  if (go == true && context.mounted) await _openStore(context, url);
}
