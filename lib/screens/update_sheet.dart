import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../core/theme.dart';
import '../core/updater.dart';
import '../core/widgets.dart';

String _mb(int bytes) => '${(bytes / 1000000).round()} MB';

void showUpdateSheet(BuildContext context) {
  if (!Updater.enabled) return;
  showAppSheet(context: context, builder: (_) => const UpdateSheet());
}

class UpdateSheet extends StatefulWidget {
  const UpdateSheet({super.key});

  @override
  State<UpdateSheet> createState() => _UpdateSheetState();
}

class _UpdateSheetState extends State<UpdateSheet> {
  final u = Updater.instance;
  bool _needsPermission = false;

  Future<void> _install() async {
    final r = await u.install();
    if (mounted) setState(() => _needsPermission = r == 'permission');
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Obx(() {
        final s = u.state.value;
        final size = u.total.value > 0 ? ' (${_mb(u.total.value)})' : '';
        final loading = s == UpdateState.downloading || s == UpdateState.waiting;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              u.hasUpdate ? 'KaasuWise ${u.version.value}' : 'You have the newest version',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              switch (s) {
                UpdateState.available =>
                  'A new version is ready to download. Your data stays as it is.',
                UpdateState.downloading => 'You can keep using the app while it downloads.',
                UpdateState.waiting => 'Waiting for the internet. It carries on by itself.',
                UpdateState.ready when _needsPermission =>
                  'Allow KaasuWise to install apps, come back here, then tap Install again.',
                UpdateState.ready => 'Downloaded. Android will ask you to confirm.',
                UpdateState.failed =>
                  'The download did not finish. Check your internet and storage, then try again.',
                _ => 'Version ${u.current.value}',
              },
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.muted, height: 1.4),
            ),
            const SizedBox(height: 20),
            if (loading) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(value: u.progress, minHeight: 10),
              ),
              const SizedBox(height: 8),
              Text(
                u.progress == null
                    ? 'Starting…'
                    : '${(u.progress! * 100).floor()}% · ${_mb(u.done.value)} of ${_mb(u.total.value)}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.muted),
              ),
              TextButton(onPressed: u.cancel, child: const Text('Cancel download')),
            ],
            if (s == UpdateState.available)
              GradientButton(
                label: 'Download$size',
                icon: Icons.download_rounded,
                onTap: u.download,
              ),
            if (s == UpdateState.failed)
              GradientButton(label: 'Try again', icon: Icons.refresh_rounded, onTap: u.download),
            if (s == UpdateState.ready)
              GradientButton(label: 'Install', icon: Icons.system_update_rounded, onTap: _install),
            if (u.hasUpdate && !loading)
              TextButton(
                onPressed: () => launchUrlString(
                  '${Updater.repo}/releases/tag/v${u.version.value}',
                  mode: LaunchMode.externalApplication,
                ),
                child: const Text('See what\'s new'),
              ),
          ],
        );
      }),
    ),
  );
}

/// A slim card on Home, shown only while there is an update to deal with.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Updater.enabled) return const SizedBox.shrink();
    final u = Updater.instance;
    return Obx(() {
      if (!u.hasUpdate) return const SizedBox.shrink();
      final p = u.progress;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GlassCard(
          onTap: () => showUpdateSheet(context),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              const Icon(Icons.system_update_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Text(switch (u.state.value) {
                  UpdateState.downloading =>
                    'Downloading ${u.version.value}${p == null ? '' : ' · ${(p * 100).floor()}%'}',
                  UpdateState.waiting => 'Update is waiting for the internet',
                  UpdateState.ready => 'KaasuWise ${u.version.value} is ready to install',
                  UpdateState.failed => 'Update did not finish. Tap to try again',
                  _ => 'KaasuWise ${u.version.value} is available',
                }, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      );
    });
  }
}
