import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Kimlerin çevrimiçi olduğunu Supabase Realtime OnlineStatus ile takip eder.
class OnlineStatus {
  OnlineStatus._();
  static final instance = OnlineStatus._();

  final online = ValueNotifier<Set<String>>({});
  RealtimeChannel? _channel;
  Timer? _heartbeat;

  SupabaseClient get _db => Supabase.instance.client;

  void start() {
    final uid = _db.auth.currentUser?.id;
    if (uid == null || _channel != null) return;

    _channel = _db.channel('online', opts: const RealtimeChannelConfig(key: 'online'))
      ..onPresenceSync((_) {
        final ids = <String>{};
        for (final state in _channel!.presenceState()) {
          for (final p in state.presences) {
            final id = p.payload['user_id'];
            if (id is String) ids.add(id);
          }
        }
        online.value = ids;
      })
      ..subscribe((status, _) async {
        if (status == RealtimeSubscribeStatus.subscribed) {
          await _channel?.track({'user_id': uid});
        }
      });

    _touch();
    _heartbeat = Timer.periodic(const Duration(minutes: 1), (_) => _touch());
  }

  Future<void> stop() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    final ch = _channel;
    _channel = null;
    if (ch != null) {
      await _touch();
      await _db.removeChannel(ch);
    }
    online.value = {};
  }

  Future<void> _touch() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) return;
    try {
      await _db.from('profiles').update({'last_seen': DateTime.now().toUtc().toIso8601String()}).eq('id', uid);
    } catch (_) {}
  }
}
