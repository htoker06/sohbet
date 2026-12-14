import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../presence.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/avatar.dart';
import 'chat_screen.dart';
import 'new_chat_screen.dart';
import 'new_group_screen.dart';
import 'profile_screen.dart';

class ChatSummary {
  ChatSummary.fromMap(Map<String, dynamic> m)
      : id = m['chat_id'] as String,
        isGroup = m['is_group'] as bool,
        title = (m['title'] as String?) ?? 'Sohbet',
        avatarUrl = m['avatar_url'] as String?,
        otherUserId = m['other_user_id'] as String?,
        lastMessage = m['last_message'] as String?,
        lastSenderId = m['last_message_sender'] as String?,
        lastAt = DateTime.parse(m['last_message_at'] as String),
        unread = (m['unread_count'] as num).toInt();

  final String id;
  final bool isGroup;
  final String title;
  final String? avatarUrl;
  final String? otherUserId;
  final String? lastMessage;
  final String? lastSenderId;
  final DateTime lastAt;
  final int unread;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<ChatSummary> _chats = [];
  bool _loading = true;
  bool _searching = false;
  String _query = '';
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _load();
    _channel = supabase
        .channel('home-$myId')
        .onPostgresChanges(event: PostgresChangeEvent.insert, schema: 'public', table: 'messages',
            callback: (_) => _load())
        .onPostgresChanges(event: PostgresChangeEvent.all, schema: 'public', table: 'chat_members',
            callback: (_) => _load())
        .subscribe();
  }

  @override
  void dispose() {
    if (_channel != null) supabase.removeChannel(_channel!);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rows = await supabase.rpc('my_chats') as List<dynamic>;
      if (!mounted) return;
      setState(() {
        _chats = rows.map((r) => ChatSummary.fromMap(r as Map<String, dynamic>)).toList();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sohbetler yüklenemedi: $e')));
    }
  }

  Future<void> _open(ChatSummary c) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: c.id,
          title: c.title,
          avatarUrl: c.avatarUrl,
          isGroup: c.isGroup,
          otherUserId: c.otherUserId,
        ),
      ),
    );
    _load();
  }

  Future<void> _go(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final visible = _query.isEmpty
        ? _chats
        : _chats.where((c) => c.title.toLowerCase().contains(_query.toLowerCase())).toList();

    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TextField(
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: const InputDecoration(
                    hintText: 'Ara...', hintStyle: TextStyle(color: Colors.white70), border: InputBorder.none),
                onChanged: (v) => setState(() => _query = v),
              )
            : const Text('Sohbet', style: TextStyle(fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            icon: Icon(_searching ? Icons.close : Icons.search),
            onPressed: () => setState(() {
              _searching = !_searching;
              _query = '';
            }),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              switch (v) {
                case 'group':
                  _go(const NewGroupScreen());
                case 'profile':
                  _go(const ProfileScreen());
                case 'logout':
                  await OnlineStatus.instance.stop();
                  await supabase.auth.signOut();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'group', child: Text('Yeni grup')),
              PopupMenuItem(value: 'profile', child: Text('Profil')),
              PopupMenuItem(value: 'logout', child: Text('Çıkış yap')),
            ],
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: visible.isEmpty
                  ? ListView(children: const [
                      SizedBox(height: 120),
                      Icon(Icons.chat_bubble_outline, size: 64, color: AppColors.muted),
                      SizedBox(height: 16),
                      Center(
                        child: Text('Henüz sohbet yok.\nSağ alttaki butona basarak başla.',
                            textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted)),
                      ),
                    ])
                  : ValueListenableBuilder<Set<String>>(
                      valueListenable: OnlineStatus.instance.online,
                      builder: (context, online, _) => ListView.builder(
                        itemCount: visible.length,
                        itemBuilder: (_, i) => _tile(visible[i], online),
                      ),
                    ),
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _go(const NewChatScreen()),
        child: const Icon(Icons.message),
      ),
    );
  }

  Widget _tile(ChatSummary c, Set<String> online) {
    final mine = c.lastSenderId == myId;
    final isOnline = !c.isGroup && c.otherUserId != null && online.contains(c.otherUserId);
    return ListTile(
      onTap: () => _open(c),
      leading: Stack(
        children: [
          Avatar(url: c.avatarUrl, isGroup: c.isGroup, radius: 26),
          if (isOnline)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
              ),
            ),
        ],
      ),
      title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Row(
        children: [
          if (mine) const Padding(
            padding: EdgeInsets.only(right: 4),
            child: Icon(Icons.done_all, size: 16, color: AppColors.muted),
          ),
          Expanded(
            child: Text(c.lastMessage ?? 'Sohbet başladı', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.muted)),
          ),
        ],
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(listTime(c.lastAt),
              style: TextStyle(fontSize: 12, color: c.unread > 0 ? AppColors.accent : AppColors.muted)),
          const SizedBox(height: 4),
          if (c.unread > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(12)),
              child: Text('${c.unread}', style: const TextStyle(color: Colors.white, fontSize: 12)),
            )
          else
            const SizedBox(height: 18),
        ],
      ),
    );
  }
}
