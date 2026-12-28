import 'dart:io';

import 'package:eqmonitor/core/data/preferences/shared/shared_preferences_data_source.dart';
import 'package:eqmonitor/core/data/preferences/shared/shared_preferences_key.dart';
import 'package:eqmonitor/feature/asset_pack/data/model/asset_pack_manifest.dart';
import 'package:eqmonitor/feature/asset_pack/data/repository/asset_pack_content_validator.dart';
import 'package:eqmonitor/feature/asset_pack/data/repository/asset_pack_storage_root_resolver.dart';
import 'package:eqmonitor/feature/asset_pack/data/repository/bundled_asset_pack_repository.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:version/version.dart';

part 'asset_pack_storage_repository.g.dart';

typedef ResolveBundledAssetPackRoot = Future<String> Function();

enum AssetPackSourceKind { bundled, downloaded }

class const AssetPackSource({
  required final AssetPackSourceKind kind,
  required final Directory rootDirectory,
  required final String? version,

  /// Pack 全体の SHA-256 を、このプロセスで検証済みか。
  final bool isContentVerified = false,
});

class const AssetPackStorageException(final String message)
    implements Exception {
  @override
  String toString() => 'AssetPackStorageException: $message';
}

class AssetPackStorageRepository({
  required SharedPreferencesDataSource preferences,
  required ResolveBundledAssetPackRoot resolveBundledRoot,
  required ResolveAssetPackStorageRoot resolveStorageRoot,
  AssetPackContentValidator contentValidator =
      const AssetPackContentValidator(),
}) {
  final SharedPreferencesDataSource _preferences = preferences;
  final ResolveBundledAssetPackRoot _resolveBundledRoot = resolveBundledRoot;
  final ResolveAssetPackStorageRoot _resolveStorageRoot = resolveStorageRoot;
  final AssetPackContentValidator _contentValidator = contentValidator;
  String? _verifiedDownloadedVersion;
  ({String version, Future<AssetPackManifest> manifest})? _inFlightValidation;
  bool _didCleanupInactiveVersions = false;

  /// 現在有効な Pack を返す。
  ///
  /// この repository の最初の呼び出し (= 起動後の最初の解決) でのみ、有効版以外の
  /// ダウンロード版を削除する。更新直後に消すと、開いている地図が旧版の
  /// pmtiles を参照し続けてタイルが欠けるため、削除は次回起動まで遅らせる。
  Future<AssetPackSource> resolveActiveSource() async {
    final source = await resolveActiveSourceWithoutCleanup();
    if (!_didCleanupInactiveVersions) {
      _didCleanupInactiveVersions = true;
      try {
        final storageRoot = await _resolveStorageRoot();
        await cleanupInactiveAssetPackVersions(
          packsRoot: Directory(p.join(storageRoot.path, 'packs')),
          activeVersion: source.kind == AssetPackSourceKind.downloaded
              ? source.version
              : null,
        );
      } on FileSystemException {
        // 削除できなくても表示には影響しない。次回起動時に再試行する。
      }
    }
    return source;
  }

  Future<AssetPackSource> resolveActiveSourceWithoutCleanup() async {
    final bundledSource = await resolveBundledAssetPackSource(
      resolveBundledRoot: _resolveBundledRoot,
    );
    final activeVersion = await _preferences.getString(
      key: SharedPreferencesKey.assetPackActiveDownloadedVersion,
    );
    if (activeVersion != null && isAssetPackVersion(activeVersion)) {
      final storageRoot = await _resolveStorageRoot();
      final activeDirectory = Directory(
        p.join(storageRoot.path, 'packs', activeVersion),
      );
      try {
        if (_verifiedDownloadedVersion != activeVersion) {
          final downloadedManifest = await validateActiveDownload(
            rootDirectory: activeDirectory,
            version: activeVersion,
          );
          final bundledManifestJson = await _contentValidator
              .readAssetPackManifestJson(
                rootDirectory: bundledSource.rootDirectory,
              );
          final bundledVersion = bundledManifestJson['pack_version'];
          if (bundledVersion is! String ||
              !isAssetPackVersion(bundledVersion)) {
            throw const AssetPackStorageException('同梱 Asset Pack のバージョンが不正です。');
          }
          if (Version.parse(bundledVersion) >
              Version.parse(downloadedManifest.packVersion)) {
            await deactivateDownloadedVersion(version: activeVersion);
            return bundledSource;
          }
          _verifiedDownloadedVersion = activeVersion;
        }
        return AssetPackSource(
          kind: AssetPackSourceKind.downloaded,
          rootDirectory: activeDirectory,
          version: activeVersion,
          isContentVerified: true,
        );
      } on Object {
        await deactivateDownloadedVersion(version: activeVersion);
        _verifiedDownloadedVersion = null;
      }
    }
    return bundledSource;
  }

  /// 起動時は地図とパラメーターが同時に解決を始めるため、検証を1回に共有する。
  Future<AssetPackManifest> validateActiveDownload({
    required Directory rootDirectory,
    required String version,
  }) {
    if (_inFlightValidation
        case (version: final inFlightVersion, :final manifest)
        when inFlightVersion == version) {
      return manifest;
    }
    final manifest = _contentValidator
        .validate(rootDirectory: rootDirectory, expectedVersion: version)
        .whenComplete(() => _inFlightValidation = null);
    _inFlightValidation = (version: version, manifest: manifest);
    return manifest;
  }

  Future<Directory> createStagingDirectory({required String version}) async {
    if (!isAssetPackVersion(version)) {
      throw const AssetPackStorageException('Asset Pack のバージョンが不正です。');
    }
    final storageRoot = await _resolveStorageRoot();
    final stagingRoot = Directory(p.join(storageRoot.path, 'staging'));
    await stagingRoot.create(recursive: true);
    return stagingRoot.createTemp('$version-');
  }

  Future<void> deactivateDownloadedVersion({required String version}) async {
    if (!isAssetPackVersion(version)) {
      return;
    }
    final activeVersion = await _preferences.getString(
      key: SharedPreferencesKey.assetPackActiveDownloadedVersion,
    );
    if (activeVersion != version) {
      return;
    }
    final storageRoot = await _resolveStorageRoot();
    await deactivateCorruptAssetPack(
      preferences: _preferences,
      directory: Directory(p.join(storageRoot.path, 'packs', version)),
    );
    _verifiedDownloadedVersion = null;
  }

  Future<void> activate({
    required Directory stagingDirectory,
    required String version,
  }) async {
    try {
      final storageRoot = await _resolveStorageRoot();
      final normalizedStorageRoot = p.normalize(p.absolute(storageRoot.path));
      final normalizedStaging = p.normalize(p.absolute(stagingDirectory.path));
      if (!isAssetPackVersion(version) ||
          !p.isWithin(normalizedStorageRoot, normalizedStaging)) {
        throw const AssetPackStorageException(
          'Asset Pack の一時保存先またはバージョンが不正です。',
        );
      }
      await _contentValidator.validate(
        rootDirectory: stagingDirectory,
        expectedVersion: version,
      );

      final packsRoot = Directory(p.join(storageRoot.path, 'packs'));
      await packsRoot.create(recursive: true);
      final destination = Directory(p.join(packsRoot.path, version));
      await installVerifiedStagingDirectory(
        stagingDirectory: stagingDirectory,
        destinationDirectory: destination,
        version: version,
        contentValidator: _contentValidator,
      );
      await _preferences.setString(
        key: SharedPreferencesKey.assetPackActiveDownloadedVersion,
        value: version,
      );
      _verifiedDownloadedVersion = version;
      // 旧版は開いている地図が参照している可能性があるため、ここでは消さず
      // 次回起動時の resolveActiveSource で削除する。
    } on AssetPackStorageException {
      rethrow;
    } on Object catch (error) {
      throw AssetPackStorageException('Asset Pack を安全に切り替えられませんでした: $error');
    }
  }

  bool isAssetPackVersion(String value) =>
      RegExp(r'^\d+\.\d+\.\d+$').hasMatch(value);

  Future<AssetPackSource> resolveBundledAssetPackSource({
    required ResolveBundledAssetPackRoot resolveBundledRoot,
  }) async {
    final directory = Directory(await resolveBundledRoot());
    final manifest = File(p.join(directory.path, 'manifest.json'));
    if (!directory.existsSync() || !manifest.existsSync()) {
      throw const AssetPackStorageException('アプリに同梱された Asset Pack を読み込めません。');
    }
    return AssetPackSource(
      kind: AssetPackSourceKind.bundled,
      rootDirectory: directory,
      version: null,
    );
  }

  Future<void> installVerifiedStagingDirectory({
    required Directory stagingDirectory,
    required Directory destinationDirectory,
    required String version,
    required AssetPackContentValidator contentValidator,
  }) async {
    if (destinationDirectory.existsSync()) {
      try {
        await contentValidator.validate(
          rootDirectory: destinationDirectory,
          expectedVersion: version,
        );
        await stagingDirectory.delete(recursive: true);
        return;
      } on Object {
        await destinationDirectory.delete(recursive: true);
      }
    }
    await stagingDirectory.rename(destinationDirectory.path);
  }

  Future<void> cleanupInactiveAssetPackVersions({
    required Directory packsRoot,
    required String? activeVersion,
  }) async {
    if (!packsRoot.existsSync()) {
      return;
    }
    await for (final entity in packsRoot.list()) {
      if (entity is Directory &&
          p.basename(entity.path) != activeVersion &&
          isAssetPackVersion(p.basename(entity.path))) {
        await entity.delete(recursive: true);
      }
    }
  }

  Future<void> deactivateCorruptAssetPack({
    required SharedPreferencesDataSource preferences,
    required Directory directory,
  }) async {
    await preferences.remove(
      key: SharedPreferencesKey.assetPackActiveDownloadedVersion,
    );
    try {
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    } on FileSystemException {
      // The preference is already cleared, so the bundled pack is used even if
      // the OS temporarily prevents cleanup. A later successful activation
      // retries removal as part of old-version cleanup.
    }
  }
}

@Riverpod(keepAlive: true)
Future<AssetPackStorageRepository> assetPackStorageRepository(Ref ref) async {
  final preferences = await ref.watch(
    sharedPreferencesDataSourceProvider.future,
  );
  return AssetPackStorageRepository(
    preferences: preferences,
    resolveBundledRoot: ref
        .watch(bundledAssetPackRepositoryProvider)
        .resolveRoot,
    resolveStorageRoot: ref.watch(assetPackStorageRootResolverProvider).resolve,
  );
}
