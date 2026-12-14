import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../utils.dart';
import '../widgets/avatar.dart';
import 'chat_screen.dart';
import 'new_group_screen.dart';

/// Kullanıcı adı veya isimle kişi arama.
Future<List<Map<String, dynamic>>> searchUsers(String q) async {
  final query = q.trim().replaceAll(RegExp(r'[%,()]'), '');
  var req = supabase.from('profiles').select('id, username, display_name, about, avatar_url').neq('id', myId);
  if (query.isNotEmpty) {
    req = req.or('username.ilike.%$query%,display_name.ilike.%$query%');
  }
  final rows = await req.order('display_name').limit(50);
  return List<Map<String, dynamic>>.from(rows);
}

class NewChatScreen extends StatefulWidget {
  const NewChatScreen({super.key});
  @override
  State<NewChatScreen> createState() => _NewChatScreenState();
}

class _NewChatScreenState extends State<NewChatScreen> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _search(String q) async {
    setState(() => _loading = true);
    try {
      final users = await searchUsers(q);
      if (mounted) setState(() => _users = users);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Arama hatası: $e')));
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _start(Map<String, dynamic> u) async {
    try {
      final chatId = await supabase.rpc('get_or_create_dm', params: {'other_user': u['id']}) as String;
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(
            chatId: chatId,
            title: u['display_name'] as String,
            avatarUrl: u['avatar_url'] as String?,
            otherUserId: u['id'] as String,
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sohbet açılamadı: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kişi seç')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                  hintText: 'İsim veya kullanıcı adı ara', prefixIcon: Icon(Icons.search), isDense: true),
              onChanged: (v) {
                _debounce?.cancel();
                _debounce = Timer(const Duration(milliseconds: 350), () => _search(v));
              },
            ),
          ),
          ListTile(
            leading: const CircleAvatar(
                backgroundColor: AppColors.accent, child: Icon(Icons.group_add, color: Colors.white)),
            title: const Text('Yeni grup', style: TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => Navigator.pushReplacement(
                context, MaterialPageRoute(builder: (_) => const NewGroupScreen())),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _users.isEmpty
                    ? const Center(child: Text('Kimse bulunamadı', style: TextStyle(color: AppColors.muted)))
                    : ListView.builder(
                        itemCount: _users.length,
                        itemBuilder: (_, i) {
                          final u = _users[i];
                          return ListTile(
                            leading: Avatar(url: u['avatar_url'] as String?),
                            title: Text(u['display_name'] as String),
                            subtitle: Text('@${u['username']} · ${u['about']}',
                                maxLines: 1, overflow: TextOverflow.ellipsis),
                            onTap: () => _start(u),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
