import 'dart:io';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/network/dio_client.dart';
import '../../data/android_release_download.dart';
import '../../data/android_update_api.dart';
import '../../data/android_update_installer.dart';

class DirectUpdateGate extends StatefulWidget {
  const DirectUpdateGate({super.key, required this.child});
  final Widget child;

  static Future<String> checkFromProfile(BuildContext context) async {
    final gate = context.findAncestorStateOfType<_DirectUpdateGateState>();
    if (gate == null) return 'Update checking is unavailable.';
    return gate._check(manual: true);
  }

  @override
  State<DirectUpdateGate> createState() => _DirectUpdateGateState();
}

class _DirectUpdateGateState extends State<DirectUpdateGate>
    with WidgetsBindingObserver {
  final _installer = const AndroidUpdateInstaller();
  late final Dio _dio = DioClient(enableDebugLogging: false).dio;
  AndroidUpdateCheck? _update;
  CancelToken? _cancel;
  String? _dismissedId;
  String? _error;
  File? _verified;
  double? _progress;
  bool _busy = false;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _check();
  }

  Future<String> _check({bool manual = false}) async {
    if (_checking) return 'Checking for updates. Please wait.';
    _checking = true;
    try {
      final package = await PackageInfo.fromPlatform();
      final build = int.parse(package.buildNumber);
      final sdk = await _installer.androidSdk();
      final update = await AndroidUpdateApi(_dio).check(build: build, sdk: sdk);
      if (!mounted) return 'Update check finished.';
      setState(() {
        if (_update?.release?.id != update.release?.id) _verified = null;
        _update = update;
        if (manual) _dismissedId = null;
      });
      if (update.status == AndroidUpdateStatus.none) {
        return 'Your app is up to date.';
      }
      if (update.status == AndroidUpdateStatus.unsupported) {
        return 'This update requires a newer Android version.';
      }
      return 'Update available.';
    } catch (_) {
      // A failed check never creates a new required-update gate.
      return 'Could not check for updates. Please try again.';
    } finally {
      _checking = false;
    }
  }

  Future<void> _start() async {
    final release = _update?.release;
    if (release == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _progress = null;
    });
    try {
      if (_verified == null) {
        final directory = await getApplicationSupportDirectory();
        _cancel = CancelToken();
        final file = await AndroidReleaseDownload(_dio).download(
          releaseId: release.id,
          sizeBytes: release.sizeBytes,
          sha256Hex: release.sha256,
          directory: Directory('${directory.path}/updates'),
          cancelToken: _cancel,
          onProgress: (received, total) {
            if (mounted) setState(() => _progress = received / total);
          },
        );
        if (!mounted) return;
        _verified = file;
      }
      final package = await PackageInfo.fromPlatform();
      final fresh = await AndroidUpdateApi(_dio).check(
        build: int.parse(package.buildNumber),
        sdk: await _installer.androidSdk(),
      );
      if (fresh.release?.id != release.id ||
          fresh.release?.sha256 != release.sha256 ||
          (fresh.status != AndroidUpdateStatus.optional &&
              fresh.status != AndroidUpdateStatus.required)) {
        await _verified?.delete();
        _verified = null;
        throw StateError('This update is no longer available. Check again.');
      }
      if (!await _installer.canInstall()) {
        await _installer.openInstallSettings();
        if (mounted) {
          setState(
            () => _error = 'Allow installations from Dr. Hair in Android settings, then tap Install again.',
          );
        }
        return;
      }
      await _installer.install(
        path: _verified!.path,
        signerSha256: release.signerSha256,
      );
    } catch (_) {
      if (mounted && _cancel?.isCancelled != true) {
        setState(
          () => _error = 'Could not complete the update. Please try again.',
        );
      }
    } finally {
      _cancel = null;
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cancel?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final update = _update;
    final release = update?.release;
    final required = update?.status == AndroidUpdateStatus.required;
    final show =
        release != null &&
        (required || update?.status == AndroidUpdateStatus.optional) &&
        (required || _dismissedId != release.id);
    return Stack(
      children: [
        widget.child,
        if (show)
          Positioned.fill(
            child: Material(
              color: Colors.black54,
              child: SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Card(
                      margin: const EdgeInsets.all(20),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                required
                                    ? 'Update required'
                                    : 'Update available',
                                style: Theme.of(context)
                                    .textTheme
                                    .headlineSmall,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Dr. Hair ${release.versionName} · ${(release.sizeBytes / 1048576).toStringAsFixed(1)} MB',
                              ),
                              if (release.releaseNotes.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Text(release.releaseNotes),
                              ],
                              if (_busy) ...[
                                const SizedBox(height: 16),
                                LinearProgressIndicator(value: _progress),
                                const SizedBox(height: 8),
                                Text(
                                  _progress == null
                                      ? 'Preparing update…'
                                      : 'Downloading ${(_progress! * 100).round()}%',
                                ),
                              ],
                              if (_error != null) ...[
                                const SizedBox(height: 12),
                                Text(
                                  _error!,
                                  style: const TextStyle(color: Colors.red),
                                ),
                              ],
                              const SizedBox(height: 20),
                              FilledButton(
                                onPressed: _busy ? null : _start,
                                child: Text(
                                  _verified == null
                                      ? 'Download update'
                                      : 'Install update',
                                ),
                              ),
                              if (_busy)
                                TextButton(
                                  onPressed: () => _cancel?.cancel(),
                                  child: const Text('Cancel download'),
                                ),
                              if (!required && !_busy)
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _dismissedId = release.id),
                                  child: const Text('Later'),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
