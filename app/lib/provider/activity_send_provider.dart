import 'dart:convert';

import 'package:localsend_app/model/cross_file.dart';
import 'package:localsend_app/provider/device_info_provider.dart';
import 'package:localsend_app/provider/http_provider.dart';
import 'package:localsend_app/provider/network/nearby_devices_provider.dart';
import 'package:localsend_app/provider/network/send_provider.dart';
import 'package:localsend_app/provider/settings_provider.dart';
import 'package:localsend_isolates/model/device.dart';
import 'package:localsend_isolates/model/file_type.dart';
import 'package:localsend_isolates/rust/api/model.dart' as rust_model;
import 'package:localsend_isolates/util/rust.dart';
import 'package:refena_flutter/refena_flutter.dart';
import 'package:uuid/uuid.dart';

const _uuid = Uuid();

/// Sends files/messages to a peer directly from the Activity conversation page.
///
/// The activity history only stores the peer alias and IP. To start a send we
/// need a full [Device], so we try, in order:
///   1. a nearby device matching the ip or alias,
///   2. an on-demand `register` request to the peer IP (same as manual sending).
final activitySendProvider = ViewProvider((ref) {
  return ActivitySendService(ref);
});

class ActivitySendService {
  final Ref _ref;

  ActivitySendService(this._ref);

  /// Resolves a Device from a known alias and the last seen IP.
  /// Returns null when the peer is unreachable.
  Future<Device?> _resolveDevice(String alias, String? ip) async {
    // 1. Check devices we already know about.
    final nearby = _ref.read(nearbyDevicesProvider).allDevices.values;
    for (final device in nearby) {
      if ((ip != null && ip.isNotEmpty && device.ip == ip) || device.alias == alias) {
        return device;
      }
    }

    // 2. Probe the peer over HTTP, exactly like the manual address dialog does.
    if (ip == null || ip.isEmpty) {
      return null;
    }
    final settings = _ref.read(settingsProvider);
    final protocol = settings.https ? rust_model.ProtocolType.https : rust_model.ProtocolType.http;
    try {
      final payload = _ref.read(deviceFullInfoProvider).toRegisterDto();
      final response = await _ref.read(httpProvider).discovery.register(
            protocol: protocol,
            ip: ip,
            port: settings.port,
            payload: payload,
          );
      // toDevice is provided by RegisterResponseDtoExt in util/rust.dart.
      return response.body.toDevice(ip, settings.port, settings.https);
    } catch (_) {
      return null;
    }
  }

  /// Sends a plain text message to the peer. Returns true on success.
  Future<bool> sendText({
    required String alias,
    required String? ip,
    required String text,
  }) async {
    final device = await _resolveDevice(alias, ip);
    if (device == null) {
      return false;
    }
    final bytes = utf8.encode(text);
    final file = CrossFile(
      name: '${_uuid.v4()}.txt',
      fileType: FileType.text,
      size: bytes.length,
      thumbnail: null,
      asset: null,
      path: null,
      bytes: bytes,
      lastModified: null,
      lastAccessed: null,
    );
    await _ref.notifier(sendProvider).startSession(
          target: device,
          files: [file],
          background: true,
          peerAliasOverride: alias,
        );
    return true;
  }

  /// Sends already-selected files to the peer. Returns true on success.
  Future<bool> sendFiles({
    required String alias,
    required String? ip,
    required List<CrossFile> files,
  }) async {
    if (files.isEmpty) {
      return false;
    }
    final device = await _resolveDevice(alias, ip);
    if (device == null) {
      return false;
    }
    await _ref.notifier(sendProvider).startSession(
          target: device,
          files: files,
          background: true,
          peerAliasOverride: alias,
        );
    return true;
  }
}
