import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:telemetry_store/telemetry_store.dart';

part 'telemetry_uploader_provider.g.dart';

@Riverpod(keepAlive: true)
TelemetryUploader telemetryUploader(Ref ref) => TelemetryUploader.disabled();
