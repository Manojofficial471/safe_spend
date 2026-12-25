import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../data/db.dart';
import 'reminders.dart';

/// True only in the GitHub build: `--dart-define=UPDATER=true`.
/// The Play Store build has no updater and no internet permission.
const updaterBuild = bool.fromEnvironment('UPDATER');

enum UpdateState { none, checking, available, downloading, waiting, ready, failed }

/// Compares versions like 1.2.10 and 1.3.0. A "v" in front and "+build" are ignored.
bool isNewer(String candidate, String current) {
  List<int>? parts(String v) {
    final m = RegExp(r'^v?(\d+)\.(\d+)(?:\.(\d+))?(?:\+\d+)?$').firstMatch(v.trim());
    return m == null ? null : [for (var i = 1; i <= 3; i++) int.parse(m[i] ?? '0')];
  }

  final a = parts(candidate), b = parts(current);
  if (a == null || b == null) return false;
  for (var i = 0; i < 3; i++) {
    if (a[i] != b[i]) return a[i] > b[i];
  }
  return false;
}

/// Finds new versions on GitHub, downloads them and opens Android's installer.
/// It only asks GitHub which release is newest: no spending data is ever sent.
class Updater {
  Updater._();
  static final instance = Updater._();

  static const repo = 'https://github.com/Manojofficial471/safe_spend';
  static const _channel = MethodChannel('kaasuwise/updater');

  static bool get enabled => updaterBuild && Platform.isAndroid;

  final state = UpdateState.none.obs;
  final version = ''.obs; // the new one, like 1.0.1
  final current = ''.obs;
  final done = 0.obs, total = 0.obs; // bytes
  final auto = true.obs;

  int? _id;
  Timer? _poll;

  double? get progress => total.value > 0 ? (done.value / total.value).clamp(0, 1) : null;
  bool get hasUpdate => !const {UpdateState.none, UpdateState.checking}.contains(state.value);

  /// On app start: picks up an earlier download, then checks at most once a day.
  Future<void> start() async {
    if (!enabled) return;
    try {
      current.value = await _channel.invokeMethod<String>('version') ?? '';
      final s = await AppDb.instance.settings();
      auto.value = s['updateAuto'] != '0';

      final id = int.tryParse(s['updateId'] ?? '');
      final v = s['updateVersion'] ?? '';
      if (id != null) {
        if (isNewer(v, current.value)) {
          _id = id;
          version.value = v;
          await _refresh();
          if (state.value == UpdateState.downloading || state.value == UpdateState.waiting) {
            _watch();
          }
        } else {
          await _forget(id); // installed: remove the file
        }
      }

      final last = int.tryParse(s['updateCheckedAt'] ?? '') ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - last;
      final due = age < 0 || age > const Duration(hours: 20).inMilliseconds;
      if (auto.value && due && !_busy) await check();
    } catch (_) {
      // Updating must never get in the way of using the app.
    }
  }

  bool get _busy => const {
    UpdateState.checking,
    UpdateState.downloading,
    UpdateState.waiting,
  }.contains(state.value);

  Future<void> setAuto(bool on) async {
    auto.value = on;
    await AppDb.instance.setSetting('updateAuto', on ? '1' : '0');
  }

  /// Returns false if GitHub could not be reached.
  Future<bool> check() async {
    if (!enabled || _busy) return true;
    final before = state.value;
    state.value = UpdateState.checking;
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      if (current.value.isEmpty) {
        current.value = await _channel.invokeMethod<String>('version') ?? '';
      }
      // /releases/latest redirects to /releases/tag/v1.2.3.
      final req = await http.headUrl(Uri.parse('$repo/releases/latest'));
      req.followRedirects = false;
      final res = await req.close().timeout(const Duration(seconds: 10));
      await res.drain<void>();
      final to = res.headers.value(HttpHeaders.locationHeader) ?? '';
      final tag = RegExp(r'/releases/tag/v([\d.]+)$').firstMatch(to)?[1];
      if (tag == null) {
        state.value = before;
        return res.statusCode < 400;
      }
      // Already have this one downloaded.
      if (before == UpdateState.ready && tag == version.value) {
        state.value = before;
        await _checked();
        return true;
      }
      if (!isNewer(tag, current.value)) {
        state.value = UpdateState.none;
        await _checked();
        return true;
      }

      // The release can appear before its APK has finished uploading.
      final apk = await (await http.headUrl(
        Uri.parse(_apk(tag)),
      )).close().timeout(const Duration(seconds: 10));
      await apk.drain<void>();
      if (apk.statusCode != 200) {
        state.value = before;
        return true;
      }
      version.value = tag;
      done.value = 0;
      total.value = apk.contentLength > 0 ? apk.contentLength : 0;
      state.value = UpdateState.available;
      await _checked();
      await _notifyOnce(tag);
      return true;
    } catch (_) {
      state.value = before;
      return false;
    } finally {
      http.close(force: true);
    }
  }

  static String _apk(String v) => '$repo/releases/download/v$v/KaasuWise.apk';

  Future<void> _checked() =>
      AppDb.instance.setSetting('updateCheckedAt', '${DateTime.now().millisecondsSinceEpoch}');

  Future<void> _notifyOnce(String v) async {
    final s = await AppDb.instance.settings();
    if (s['updateNotified'] == v) return;
    await Reminders.show(
      id: 990001,
      title: 'KaasuWise $v is here',
      body: 'Tap to download the update. Your data stays as it is.',
      payload: 'update',
    );
    await AppDb.instance.setSetting('updateNotified', v);
  }

  Future<void> download() async {
    if (_busy || version.value.isEmpty) return;
    state.value = UpdateState.downloading;
    done.value = 0;
    try {
      if (_id != null) await _forget(_id!);
      _id = await _channel.invokeMethod<int>('download', {
        'url': _apk(version.value),
        'title': 'KaasuWise ${version.value}',
      });
      await AppDb.instance.setSetting('updateId', '$_id');
      await AppDb.instance.setSetting('updateVersion', version.value);
      _watch();
    } catch (_) {
      state.value = UpdateState.failed;
    }
  }

  Future<void> cancel() async {
    _poll?.cancel();
    if (_id != null) await _forget(_id!);
    done.value = 0;
    state.value = UpdateState.available;
  }

  /// Returns 'opened', 'permission' (settings were opened first) or 'bad'.
  Future<String> install() async {
    var r = 'bad';
    try {
      r = await _channel.invokeMethod<String>('install') ?? 'bad';
    } catch (_) {}
    if (r == 'bad') {
      if (_id != null) await _forget(_id!);
      state.value = UpdateState.failed;
    }
    return r;
  }

  void _watch() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(milliseconds: 600), (_) => _refresh());
  }

  Future<void> _refresh() async {
    final id = _id;
    if (id == null) return;
    final m = await _channel.invokeMapMethod<String, Object>('status', id);
    if (m == null || id != _id) return; // cancelled meanwhile
    done.value = m['done'] as int;
    final t = m['total'] as int;
    if (t > 0) total.value = t;
    state.value = switch (m['state']) {
      'done' => UpdateState.ready,
      'running' => UpdateState.downloading,
      'paused' => UpdateState.waiting,
      'failed' => UpdateState.failed,
      _ => UpdateState.available, // cancelled from the notification
    };
    if (state.value != UpdateState.downloading && state.value != UpdateState.waiting) {
      _poll?.cancel();
    }
  }

  Future<void> _forget(int id) async {
    _id = null;
    await _channel.invokeMethod<void>('clear', id);
    await AppDb.instance.delete('settings', 'key', 'updateId');
  }
}
