import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:keyel/core/ota/ota_models.dart';
import 'package:keyel/core/ota/ota_platform.dart';
import 'package:keyel/ui/l10n/l10n.dart';
import 'package:path_provider/path_provider.dart';

/// Progress callback reporting received bytes, total expected bytes, and fraction (0.0 to 1.0).
typedef OtaDownloadProgressCallback = void Function(
  int receivedBytes,
  int totalBytes,
  double progress,
);

/// Strict 64-hex SHA-256, the only checksum format we install against.
final RegExp _checksumPattern = RegExp(r'^[a-fA-F0-9]{64}$');

/// Whether [value] is a usable SHA-256 checksum.
///
/// A missing or malformed checksum must fail closed: an unverified APK is
/// never offered as an update, downloaded, or handed to the installer.
bool isValidOtaChecksum(String? value) =>
    value != null && _checksumPattern.hasMatch(value.trim());

/// Service providing network release checks, chunked APK downloading,
/// SHA-256 verification and handoff to the platform installer.
class OtaService {
  /// Creates the service with default or custom platform / HTTP client.
  new({
    this.repo = 'Abdogouhmad/keyel',
    http.Client? client,
    OtaPlatform? platform,
    this.customManifestUrl,
  }) : _client = client ?? http.Client(),
       platform = platform ?? const OtaPlatform();

  /// GitHub repository in `owner/repo` format.
  final String repo;

  /// Optional custom manifest URL overriding the built-in release source.
  final String? customManifestUrl;

  final http.Client _client;

  /// Platform adapter used for OS detection and install handoff.
  final OtaPlatform platform;

  OtaPlatform get _platform => platform;

  /// URI of the manifest for [channel].
  ///
  /// Stable and beta are separate committed files so a prerelease can never
  /// replace a verified stable version. `raw.githubusercontent.com` is fronted
  /// by a CDN that can serve a stale copy for minutes after a release is
  /// committed; a per-request timestamp varies the cache key. Existing query
  /// parameters (including those of a custom URL) are preserved.
  Uri manifestUri({OtaChannel channel = OtaChannel.stable, DateTime? now}) {
    final base =
        customManifestUrl ??
        (channel == OtaChannel.beta
            ? 'https://raw.githubusercontent.com/$repo/main/update_manifest_beta.json'
            : 'https://raw.githubusercontent.com/$repo/main/update_manifest.json');
    final uri = Uri.parse(base);
    final query = Map<String, String>.from(uri.queryParameters);
    query['ts'] = (now ?? DateTime.now()).millisecondsSinceEpoch.toString();
    return uri.replace(queryParameters: query);
  }

  /// Checks for newer releases matching the selected [channel].
  Future<OtaRelease?> checkForUpdate({
    required String currentVersion,
    OtaChannel channel = OtaChannel.stable,
  }) async {
    final releases = await fetchReleases(channel: channel);
    if (releases.isEmpty) return null;

    final candidates = releases.where((release) {
      return channel != OtaChannel.stable || !release.isPrerelease;
    }).toList()..sort((a, b) => compareVersions(b.version, a.version));

    for (final release in candidates) {
      if (compareVersions(release.version, currentVersion) > 0) {
        return release;
      }
    }
    return null;
  }

  /// Fetches the candidate releases for [channel].
  ///
  /// Both channels read a committed manifest rewritten by the release workflow:
  /// `update_manifest.json` for stable and `update_manifest_beta.json` for beta.
  /// This keeps the same fail-closed SHA-256 gate for prereleases and avoids
  /// the unauthenticated GitHub API's rate limit. A `customManifestUrl`
  /// overrides both and is parsed as either a manifest or a release object.
  Future<List<OtaRelease>> fetchReleases({
    OtaChannel channel = OtaChannel.stable,
  }) async {
    final uri = manifestUri(channel: channel);

    final response = await _client
        .get(
          uri,
          headers: {
            'Accept': 'application/json',
            'Cache-Control': 'no-cache',
            'User-Agent': 'Keyel-OTA-Updater',
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode != 200) {
      throw HttpException(
        currentL10n.otaCheckFailedHttp('${response.statusCode}'),
        uri: uri,
      );
    }

    final dynamic decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      // The committed OTA manifest is a single-release object.
      final manifest = _parseManifest(decoded);
      if (manifest != null) return [manifest];
      final single = _parseSingleRelease(decoded);
      return single != null ? [single] : [];
    }
    if (decoded is! List) return [];

    final releases = <OtaRelease>[];
    for (final item in decoded) {
      if (item is Map<String, dynamic>) {
        final parsed = _parseSingleRelease(item);
        if (parsed != null) {
          releases.add(parsed);
        }
      }
    }
    return releases;
  }

  /// Parses the committed OTA manifest (`update_manifest.json`).
  ///
  /// Returns `null` when [json] is not a manifest (for example a GitHub release
  /// object), so the caller can fall back to [_parseSingleRelease].
  OtaRelease? _parseManifest(Map<String, dynamic> json) {
    final version = (json['latestVersionName'] as String? ?? '').trim();
    final publishedAtStr = json['publishedAt'] as String?;
    final declaredChannel = json['channel'] as String?;
    final releaseNotes = json['releaseNotes'] as String? ?? '';
    final publishedAt = publishedAtStr != null
        ? DateTime.tryParse(publishedAtStr) ?? DateTime.now()
        : DateTime.now();

    // Preferred format: platform-specific assets.
    final assets = json['assets'];
    if (assets is Map<String, dynamic>) {
      final picked = _pickManifestAsset(assets);
      if (picked != null) {
        final url = (picked['url'] as String? ?? '').trim();
        final sha256 = picked['sha256'] as String?;
        if (url.isNotEmpty && isValidOtaChecksum(sha256)) {
          return OtaRelease(
            version: version,
            tagName: (json['tagName'] as String? ?? 'v$version').trim(),
            title: (json['title'] as String? ?? 'Keyel $version').trim(),
            releaseNotes: releaseNotes,
            publishedAt: publishedAt,
            downloadUrl: url,
            fileName: (picked['fileName'] as String? ?? url.split('/').last)
                .trim(),
            fileSize: picked['size'] as int? ?? 0,
            sha256: sha256!.trim(),
            isPrerelease:
                json['isPrerelease'] == true || declaredChannel == 'beta',
            versionCode: json['latestVersionCode'] as int?,
            minSupportedVersionCode: json['minSupportedVersionCode'] as int?,
            isMandatory: json['mandatory'] == true,
          );
        }
      }
      // An assets map was present but had no usable entry for this OS.
      // Do not silently fall back to another OS package.
      return null;
    }

    // Backward-compatible Android-only manifest.
    if (_manifestOsKey() != 'android') return null;
    final apkUrl = (json['apkUrl'] as String? ?? '').trim();
    if (version.isEmpty || apkUrl.isEmpty) return null;
    final sha256 = json['sha256'] as String?;
    if (!isValidOtaChecksum(sha256)) return null;
    return OtaRelease(
      version: version,
      tagName: 'v$version',
      title: 'Keyel $version',
      releaseNotes: releaseNotes,
      publishedAt: publishedAt,
      downloadUrl: apkUrl,
      fileName: apkUrl.split('/').last,
      fileSize: json['size'] as int? ?? 0,
      sha256: sha256!.trim(),
      isPrerelease: json['isPrerelease'] == true || declaredChannel == 'beta',
      versionCode: json['latestVersionCode'] as int?,
      minSupportedVersionCode: json['minSupportedVersionCode'] as int?,
      isMandatory: json['mandatory'] == true,
    );
  }

  Map<String, dynamic>? _pickManifestAsset(Map<String, dynamic> assets) {
    final osKey = _manifestOsKey();
    final byOs = assets[osKey];
    if (byOs is Map<String, dynamic>) return byOs;

    // Fallback: scan values for a matching OS token / extension.
    final hints = _preferredAssetHints();
    for (final value in assets.values) {
      if (value is! Map<String, dynamic>) continue;
      final name =
          ((value['fileName'] as String?) ?? (value['url'] as String?) ?? '')
              .toLowerCase();
      if (_matchesOsAssetName(name, osKey: osKey, hints: hints)) return value;
    }
    return null;
  }

  String _manifestOsKey() {
    final label = _platform.currentOsLabel.toLowerCase();
    return switch (label) {
      'android' => 'android',
      'linux' => 'linux',
      'macos' => 'macos',
      'windows' => 'windows',
      _ => label,
    };
  }

  List<String> _preferredAssetHints() {
    return switch (_manifestOsKey()) {
      'android' => const ['.apk'],
      'linux' => const ['.appimage', '.tar.gz'],
      'macos' => const ['.dmg', '.zip'],
      'windows' => const ['.exe', '.zip'],
      _ => const [],
    };
  }

  bool _matchesOsAssetName(
    String name, {
    required String osKey,
    required List<String> hints,
  }) {
    if (name.isEmpty || hints.isEmpty) return false;
    final hasHint = hints.any(name.contains);
    if (!hasHint) return false;
    return switch (osKey) {
      'android' => name.endsWith('.apk'),
      'linux' => name.contains('linux'),
      'macos' => name.contains('macos'),
      'windows' => name.contains('windows'),
      _ => true,
    };
  }

  OtaRelease? _parseSingleRelease(Map<String, dynamic> json) {
    final tagName = json['tag_name'] as String? ?? '';
    var version = tagName;
    if (version.startsWith('v') || version.startsWith('V')) {
      version = version.substring(1);
    }
    if (version.isEmpty) return null;

    final name = json['name'] as String? ?? 'Release $tagName';
    final body = json['body'] as String? ?? '';
    final prerelease = json['prerelease'] as bool? ?? false;
    final publishedAtStr = json['published_at'] as String?;
    final publishedAt = publishedAtStr != null
        ? DateTime.tryParse(publishedAtStr) ?? DateTime.now()
        : DateTime.now();

    final assets = json['assets'] as List<dynamic>? ?? [];
    final chosenAsset = _pickReleaseAsset(assets);
    if (chosenAsset == null) return null;

    final downloadUrl = chosenAsset['browser_download_url'] as String? ?? '';
    if (downloadUrl.isEmpty) return null;

    final fileName = chosenAsset['name'] as String? ?? 'keyel-update';
    final fileSize = chosenAsset['size'] as int? ?? 0;

    // Prefer GitHub's asset digest; fall back to a hash in the release body
    // for custom release sources that publish it as prose.
    String? sha256Checksum;
    final digest = chosenAsset['digest'] as String?;
    if (digest != null && digest.startsWith('sha256:')) {
      sha256Checksum = digest.substring('sha256:'.length);
    }
    if (!isValidOtaChecksum(sha256Checksum)) {
      final hashRegex = RegExp(r'\b([a-fA-F0-9]{64})\b');
      final match = hashRegex.firstMatch(body);
      if (match != null) {
        sha256Checksum = match.group(1);
      }
    }
    // The GitHub Releases body is authored text, so the hash may be absent or
    // malformed. Fail closed instead of installing an unverified package.
    if (!isValidOtaChecksum(sha256Checksum)) return null;

    return OtaRelease(
      version: version,
      tagName: tagName,
      title: name,
      releaseNotes: body,
      publishedAt: publishedAt,
      downloadUrl: downloadUrl,
      fileName: fileName,
      fileSize: fileSize,
      sha256: sha256Checksum!.trim(),
      isPrerelease: prerelease,
    );
  }

  Map<String, dynamic>? _pickReleaseAsset(List<dynamic> assets) {
    final osKey = _manifestOsKey();
    final hints = _preferredAssetHints();
    Map<String, dynamic>? firstMatch;
    var firstRank = 1 << 30;
    for (final asset in assets) {
      if (asset is! Map<String, dynamic>) continue;
      final name = (asset['name'] as String? ?? '').toLowerCase();
      if (!_matchesOsAssetName(name, osKey: osKey, hints: hints)) continue;

      final rank = _assetRank(name, osKey: osKey, hints: hints);
      if (firstMatch == null || rank < firstRank) {
        firstMatch = asset;
        firstRank = rank;
      }
    }
    if (firstMatch != null) return firstMatch;

    // Legacy fallback: only Android releases may fall back to a generic APK.
    if (osKey != 'android') return null;
    for (final asset in assets) {
      if (asset is Map<String, dynamic>) {
        final name = (asset['name'] as String? ?? '').toLowerCase();
        if (name.endsWith('.apk')) return asset;
      }
    }
    return null;
  }

  int _assetRank(
    String name, {
    required String osKey,
    required List<String> hints,
  }) {
    final hintRank = hints.indexWhere(name.contains);
    var rank = hintRank >= 0 ? hintRank * 10 : 100;
    if (osKey == 'android') {
      // Universal is the safest default (matches the signed OTA manifest).
      if (name.contains('universal')) rank -= 2;
      if (name.contains('arm64') || name.contains('aarch64')) rank += 1;
      if (name.contains('armeabi') || name.contains('v7a')) rank += 2;
    } else {
      if (name.contains('x86_64') ||
          name.contains('amd64') ||
          name.contains('x64')) {
        rank -= 1;
      }
    }
    return rank;
  }

  /// Downloads the release APK with chunking, calculates SHA-256 on the fly,
  /// and writes to temporary storage.
  Future<File> downloadRelease(
    OtaRelease release, {
    OtaDownloadProgressCallback? onProgress,
    CancelToken? cancelToken,
  }) async {
    // Second line of defence: callers may construct a release directly rather
    // than going through the parsers. Never fetch or install without a hash.
    if (!isValidOtaChecksum(release.sha256)) {
      throw StateError(currentL10n.otaRefuseUnverifiedDownload);
    }
    final downloadUri = Uri.tryParse(release.downloadUrl);
    if (downloadUri == null ||
        !downloadUri.isAbsolute ||
        downloadUri.scheme.toLowerCase() != 'https') {
      throw StateError(currentL10n.otaInsecureUrl);
    }

    final tempDir = await getTemporaryDirectory();
    final cleanFileName = release.fileName.replaceAll(RegExp(r'[^\w\.-]'), '_');
    final saveFile = File('${tempDir.path}/$cleanFileName');

    if (saveFile.existsSync()) {
      try {
        saveFile.deleteSync();
      } on Object catch (_) {}
    }

    final request = http.Request('GET', downloadUri);
    request.headers['User-Agent'] = 'Keyel-OTA-Updater';
    final streamedResponse = await _client.send(request);

    // The client follows redirects, so the manifest's HTTPS URL is not enough:
    // a redirect to plain HTTP must be refused just like the original URL.
    final finalUri = streamedResponse.request?.url;
    if (finalUri != null && finalUri.scheme.toLowerCase() != 'https') {
      await streamedResponse.stream.drain<void>();
      throw StateError(currentL10n.otaInsecureUrl);
    }

    if (streamedResponse.statusCode != 200) {
      throw HttpException(
        currentL10n.otaDownloadFailedHttp('${streamedResponse.statusCode}'),
        uri: downloadUri,
      );
    }

    final totalBytes = streamedResponse.contentLength ?? release.fileSize;
    var receivedBytes = 0;

    final sink = saveFile.openWrite();

    try {
      await for (final chunk in streamedResponse.stream) {
        if (cancelToken?.isCancelled == true) {
          await sink.close();
          if (saveFile.existsSync()) saveFile.deleteSync();
          throw CancellationException(currentL10n.otaDownloadCancelled);
        }

        sink.add(chunk);
        receivedBytes += chunk.length;

        if (onProgress != null) {
          final fraction = totalBytes > 0 ? (receivedBytes / totalBytes) : 0.0;
          onProgress(receivedBytes, totalBytes, fraction.clamp(0.0, 1.0));
        }
      }

      await sink.flush();
      await sink.close();
    } on Object catch (_) {
      await sink.close();
      if (saveFile.existsSync()) {
        try {
          saveFile.deleteSync();
        } on Object catch (_) {}
      }
      rethrow;
    }

    // Verification is mandatory, never conditional (see T13).
    final digest = await sha256.bind(saveFile.openRead()).first;
    final computed = digest.toString().toLowerCase();
    final expected = release.sha256!.trim().toLowerCase();
    if (computed != expected) {
      if (saveFile.existsSync()) {
        try {
          saveFile.deleteSync();
        } on Object catch (_) {}
      }
      throw StateError(currentL10n.otaChecksumMismatch(expected, computed));
    }

    return saveFile;
  }

  /// Verifies an APK file's SHA-256 against an expected hash.
  Future<bool> verifyFileChecksum(File file, String expectedSha256) async {
    if (!file.existsSync()) return false;
    final bytes = await file.readAsBytes();
    final digest = sha256.convert(bytes);
    return digest.toString().toLowerCase() ==
        expectedSha256.trim().toLowerCase();
  }

  /// Hands off an APK file to Android for installation.
  Future<bool> installApk(String filePath) {
    return _platform.installApk(filePath);
  }

  /// Checks if permission to install unknown apps is granted.
  Future<bool> canInstallPackages() {
    return _platform.canInstallPackages();
  }

  /// Opens install-unknown-apps permission settings.
  Future<void> openInstallPermissionSettings() {
    return _platform.openInstallPermissionSettings();
  }
}

/// Token to allow user to abort an in-flight download.
class CancelToken {
  bool _cancelled = false;

  /// Returns true if cancelled.
  bool get isCancelled => _cancelled;

  /// Signals cancellation.
  void cancel() {
    _cancelled = true;
  }
}

/// Exception thrown when download is user-cancelled.
class CancellationException implements Exception {
  /// Creates the exception with a message.
  const new(this.message);

  /// Human-readable explanation.
  final String message;

  @override
  String toString() => message;
}
