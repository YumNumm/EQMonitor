import 'dart:convert';
import 'dart:io';

import 'package:eqmonitor/feature/asset_pack/data/model/asset_pack_manifest.dart';
import 'package:eqmonitor/feature/asset_pack/data/model/asset_pack_not_ready_exception.dart';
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

  /// Reads and parses `manifest.json` from the Asset Pack root.
  Future<AssetPackManifest> readManifest() async {
    if (_resolvePackSource case final resolveSource?) {
      return withDownloadedAssetPackFallback(
        resolveSource: resolveSource,
        deactivateDownloadedSource: _deactivateDownloadedSource,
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
        operation: (source) => operation(
          AssetPackReader(
            readManifest: () => readAssetPackManifestFile(
              File(p.join(source.rootDirectory.path, 'manifest.json')),
            ),
            resolveAsset: (id) => resolveAssetPackAssetFromRoot(
              id: id,
              rootDirectory: source.rootDirectory,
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
  /// the resolved file is missing/empty on disk, or its byte length doesn't
  /// match the manifest's `size_bytes`.
  ///
  /// SHA-256 は Pack の導入時に検証済みで、起動ごとの再計算は地図表示を遅らせるため行わない。
  Future<File> resolveAsset(AssetPackAssetId id) async {
    if (_resolvePackSource case final resolveSource?) {
      return withDownloadedAssetPackFallback(
        resolveSource: resolveSource,
        deactivateDownloadedSource: _deactivateDownloadedSource,
        operation: (source) => resolveAssetPackAssetFromRoot(
          id: id,
          rootDirectory: source.rootDirectory,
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
    );
  }

  Future<T> withDownloadedAssetPackFallback<T>({
    required ResolveAssetPackSource resolveSource,
    required DeactivateDownloadedAssetPackSource? deactivateDownloadedSource,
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
    return file;
  }
}
