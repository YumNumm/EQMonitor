import 'dart:convert';
import 'dart:io';

import 'package:eqmonitor/feature/asset_pack/data/model/asset_pack_manifest.dart';
import 'package:eqmonitor/feature/asset_pack/data/model/asset_pack_not_ready_exception.dart';
import 'package:eqmonitor/feature/asset_pack/data/repository/asset_pack_file_hasher.dart';
import 'package:eqmonitor/feature/asset_pack/data/repository/asset_pack_storage_repository.dart';
import 'package:path/path.dart' as p;
import 'package:riverpod_annotation/riverpod_annotation.dart';

export 'package:eqmonitor/feature/asset_pack/data/model/asset_pack_not_ready_exception.dart';

part 'asset_pack_repository.g.dart';

@Riverpod(keepAlive: true)
AssetPackRepository assetPackRepository(Ref ref) => AssetPackRepository(
  resolvePackSource: () async {
    final storage = await ref.read(assetPackStorageRepositoryProvider.future);
    return storage.resolveActiveSource();
  },
  deactivateDownloadedSource: (source) async {
    final version = source.version;
    if (version == null) {
      return;
    }
    final storage = await ref.read(assetPackStorageRepositoryProvider.future);
    await storage.deactivateDownloadedVersion(version: version);
  },
);

/// Pack ルートからの相対パスを、読み取り可能な絶対パスへ解決する。
typedef ResolveAssetPackFile = Future<String> Function(String relativePath);
typedef ResolveAssetPackSource = Future<AssetPackSource> Function();
typedef DeactivateDownloadedAssetPackSource = Future<void> Function(
  AssetPackSource source,
);

/// 1つの Pack ソースに固定された読み取り手段。
///
/// [AssetPackRepository.readFromActivePack] の中で使い、manifest と各アセットが
/// 同じ Pack から読まれることを保証する。
final class const AssetPackReader({
  required final Future<AssetPackManifest> Function() readManifest,
  required final Future<File> Function(AssetPackAssetId id) resolveAsset,
});

/// Reads `manifest.json` and individual assets from the active local pack.
///
/// A verified R2 download is preferred. If it is missing or corrupt,
/// [AssetPackStorageRepository] deactivates it and returns the immutable pack
/// bundled with the installed app. There is no fake-data fallback.
class AssetPackRepository({
  ResolveAssetPackFile? resolvePackFile,
  Future<String> Function()? resolvePackRoot,
  ResolveAssetPackSource? resolvePackSource,
  DeactivateDownloadedAssetPackSource? deactivateDownloadedSource,
  AssetPackFileHasher fileHasher = const AssetPackFileHasher(),
}) {
  this
    : assert(
        resolvePackSource == null ||
            (resolvePackFile == null && resolvePackRoot == null),
      ),
      assert(
        resolvePackSource != null ||
            resolvePackFile != null ||
            resolvePackRoot != null,
        'Asset Pack の解決手段をいずれか1つ指定してください',
      );

  final ResolveAssetPackFile? _resolvePackFile =
      resolvePackFile ??
      (resolvePackRoot == null
          ? null
          : (relativePath) async => '${await resolvePackRoot()}/$relativePath');
  final ResolveAssetPackSource? _resolvePackSource = resolvePackSource;
  final DeactivateDownloadedAssetPackSource? _deactivateDownloadedSource =
      deactivateDownloadedSource;

  final AssetPackFileHasher _fileHasher = fileHasher;

  /// Ids whose SHA-256 has already been verified against the manifest during
  /// this repository instance's lifetime, keyed by
  /// `'<packVersion>:<assetId>'`.
  ///
  /// SHA-256 hashing streams the entire file (over 10MB for the base map
  /// pmtiles), so it runs at most **once per (packVersion, asset) per
  /// repository instance** — this is a deliberate once-per-session semantic.
  /// The cheap length check still runs on *every* [resolveAsset] call.
  final Set<String> _verifiedSha256Keys = <String>{};

  /// Reads and parses `manifest.json` from the Asset Pack root.
  Future<AssetPackManifest> readManifest() async {
    if (_resolvePackSource case final resolveSource?) {
      return withDownloadedAssetPackFallback(
        resolveSource: resolveSource,
        deactivateDownloadedSource: _deactivateDownloadedSource,
        verifiedSha256Keys: _verifiedSha256Keys,
        operation: (source) => readAssetPackManifestFile(
          File(p.join(source.rootDirectory.path, 'manifest.json')),
        ),
      );
    }
    return readAssetPackManifestFile(
      File(await requireResolvePackFile()('manifest.json')),
    );
  }

  /// 1つの Pack ソースに固定して [operation] を実行する。
  ///
  /// ダウンロード版で整合性検証、または [operation] 内での内容の解析が失敗した
  /// 場合は、ダウンロード版を無効化して同梱版で1回だけ再実行する。
  /// 同梱版でも失敗した場合はそのエラーをそのまま伝播する。
  Future<T> readFromActivePack<T>(
    Future<T> Function(AssetPackReader reader) operation,
  ) async {
    if (_resolvePackSource case final resolveSource?) {
      return withDownloadedAssetPackFallback(
        resolveSource: resolveSource,
        deactivateDownloadedSource: _deactivateDownloadedSource,
        verifiedSha256Keys: _verifiedSha256Keys,
        operation: (source) => operation(
          AssetPackReader(
            readManifest: () => readAssetPackManifestFile(
              File(p.join(source.rootDirectory.path, 'manifest.json')),
            ),
            resolveAsset: (id) => resolveAssetPackAssetFromRoot(
              id: id,
              rootDirectory: source.rootDirectory,
              verifiedSha256Keys: _verifiedSha256Keys,
              isContentVerified: source.isContentVerified,
            ),
          ),
        ),
      );
    }
    return operation(
      AssetPackReader(readManifest: readManifest, resolveAsset: resolveAsset),
    );
  }

  /// [_resolvePackSource] を持たない構成でのみ使う、単一 Pack ルート向けの
  /// ファイル解決。コンストラクタの assert でどちらか一方は必ず与えられるが、
  /// release build で assert が無効な場合でも偽データを返さず失敗させる。
  ResolveAssetPackFile requireResolvePackFile() {
    if (_resolvePackFile case final resolvePackFile?) {
      return resolvePackFile;
    }
    throw const AssetPackNotReadyException('Asset Pack の解決手段が設定されていません。');
  }

  /// Resolves the absolute [File] for [id], as listed in `manifest.json`,
  /// verifying its integrity against the manifest before returning.
  ///
  /// Throws [AssetPackNotReadyException] if the manifest doesn't list [id],
  /// the resolved file is missing/empty on disk, its byte length doesn't
  /// match the manifest's `size_bytes`, or its SHA-256 doesn't match the
  /// manifest's `sha256`. For life-critical station data a partially
  /// corrupted (nonempty) file must fail loudly rather than pass through.
  ///
  /// Integrity checks are performance-tiered: the `size_bytes` length check
  /// (a cheap `stat`) runs on every call, while the SHA-256 check streams
  /// the whole file and therefore runs at most once per
  /// (`packVersion`, `id`) per repository instance (see
  /// [_verifiedSha256Keys]).
  Future<File> resolveAsset(AssetPackAssetId id) async {
    if (_resolvePackSource case final resolveSource?) {
      return withDownloadedAssetPackFallback(
        resolveSource: resolveSource,
        deactivateDownloadedSource: _deactivateDownloadedSource,
        verifiedSha256Keys: _verifiedSha256Keys,
        operation: (source) => resolveAssetPackAssetFromRoot(
          id: id,
          rootDirectory: source.rootDirectory,
          verifiedSha256Keys: _verifiedSha256Keys,
          isContentVerified: source.isContentVerified,
        ),
      );
    }
    final manifest = await readManifest();
    final item = manifest.findAsset(id);
    if (item == null) {
      throw AssetPackNotReadyException(
        'Asset Pack manifest does not contain required asset: $id',
      );
    }
    final file = File(await requireResolvePackFile()(item.path));
    return verifyResolvedAssetPackAsset(
      file: file,
      item: item,
      manifest: manifest,
      verifiedSha256Keys: _verifiedSha256Keys,
    );
  }

  Future<AssetPackManifest> readAssetPackManifestFile(File file) async {
    if (!file.existsSync()) {
      throw AssetPackNotReadyException(
        'Asset Pack manifest.json not found at ${file.path}',
      );
    }
    final String raw;
    try {
      raw = await file.readAsString();
    } on Object catch (error) {
      throw AssetPackNotReadyException(
        'Failed to read Asset Pack manifest.json (${file.path}): $error',
      );
    }
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'Asset Pack manifest.json root must be an object',
        );
      }
      return AssetPackManifest.fromJson(decoded);
    } on Object catch (error) {
      throw AssetPackNotReadyException(
        'Invalid Asset Pack manifest.json (${file.path}): $error',
      );
    }
  }

  Future<File> resolveAssetPackAssetFromRoot({
    required AssetPackAssetId id,
    required Directory rootDirectory,
    required Set<String> verifiedSha256Keys,
    required bool isContentVerified,
  }) async {
    final manifest = await readAssetPackManifestFile(
      File(p.join(rootDirectory.path, 'manifest.json')),
    );
    final item = manifest.findAsset(id);
    if (item == null) {
      throw AssetPackNotReadyException(
        'Asset Pack manifest does not contain required asset: $id',
      );
    }
    return verifyResolvedAssetPackAsset(
      file: File(p.join(rootDirectory.path, item.path)),
      item: item,
      manifest: manifest,
      verifiedSha256Keys: verifiedSha256Keys,
      isContentVerified: isContentVerified,
    );
  }

  Future<T> withDownloadedAssetPackFallback<T>({
    required ResolveAssetPackSource resolveSource,
    required DeactivateDownloadedAssetPackSource? deactivateDownloadedSource,
    required Set<String> verifiedSha256Keys,
    required Future<T> Function(AssetPackSource source) operation,
  }) async {
    final source = await resolveSource();
    try {
      return await operation(source);
    } on Object {
      // ダウンロード版の内容をこのアプリが解釈できない場合 (JSON 解析失敗など)
      // も同梱版へ戻すため、例外の種類は限定しない。
      if (source.kind != AssetPackSourceKind.downloaded ||
          deactivateDownloadedSource == null) {
        rethrow;
      }
      await deactivateDownloadedSource(source);
      final version = source.version;
      if (version != null) {
        verifiedSha256Keys.removeWhere((key) => key.startsWith('$version:'));
      }
      final fallback = await resolveSource();
      if (fallback.kind == AssetPackSourceKind.downloaded) {
        rethrow;
      }
      return operation(fallback);
    }
  }

  Future<File> verifyResolvedAssetPackAsset({
    required File file,
    required AssetPackManifestItem item,
    required AssetPackManifest manifest,
    required Set<String> verifiedSha256Keys,
    bool isContentVerified = false,
  }) async {
    final id = item.id;
    if (!file.existsSync()) {
      throw AssetPackNotReadyException('Asset file not found: ${file.path}');
    }
    final size = await file.length();
    if (size == 0) {
      throw AssetPackNotReadyException('Asset file is empty: ${file.path}');
    }
    if (size != item.sizeBytes) {
      throw AssetPackNotReadyException(
        'Asset size mismatch for $id (${file.path}): '
        'expected ${item.sizeBytes} bytes, got $size bytes',
      );
    }
    final sha256Key = '${manifest.packVersion}:${id.name}';
    if (!isContentVerified && !verifiedSha256Keys.contains(sha256Key)) {
      final actual = await _fileHasher.sha256Hex(file);
      if (actual != item.sha256) {
        throw AssetPackNotReadyException(
          'Asset sha256 mismatch for $id (${file.path}): '
          'expected ${item.sha256}, got $actual',
        );
      }
      verifiedSha256Keys.add(sha256Key);
    }
    return file;
  }
}
