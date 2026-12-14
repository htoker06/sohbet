import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../utils.dart';
import '../widgets/avatar.dart';
import 'chat_screen.dart';
import 'new_chat_screen.dart';

class NewGroupScreen extends StatefulWidget {
  const NewGroupScreen({super.key});
  @override
  State<NewGroupScreen> createState() => _NewGroupScreenState();
}

class _NewGroupScreenState extends State<NewGroupScreen> {
  final _name = TextEditingController();
  final Map<String, Map<String, dynamic>> _selected = {};
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    _search('');
  }

  Future<void> _search(String q) async {
    try {
      final users = await searchUsers(q);
      if (mounted) setState(() => _users = users);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty || _selected.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Grup adı yaz ve en az bir kişi seç.')));
      return;
    }
    setState(() => _creating = true);
    try {
      final chatId = await supabase.rpc('create_group',
          params: {'group_name': name, 'member_ids': _selected.keys.toList()}) as String;
      if (!mounted) return;
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => ChatScreen(chatId: chatId, title: name, isGroup: true)));
    } catch (e) {
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Grup oluşturulamadı: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yeni grup')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: TextField(
              controller: _name,
              maxLength: 40,
              decoration: const InputDecoration(labelText: 'Grup adı', prefixIcon: Icon(Icons.group)),
            ),
          ),
          if (_selected.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: _selected.values
                    .map((u) => Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Chip(
                            label: Text(u['display_name'] as String),
                            onDeleted: () => setState(() => _selected.remove(u['id'])),
                          ),
                        ))
                    .toList(),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(hintText: 'Kişi ara', prefixIcon: Icon(Icons.search), isDense: true),
              onChanged: _search,
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    itemCount: _users.length,
                    itemBuilder: (_, i) {
                      final u = _users[i];
                      final id = u['id'] as String;
                      return CheckboxListTile(
                        value: _selected.containsKey(id),
                        activeColor: AppColors.primary,
                        secondary: Avatar(url: u['avatar_url'] as String?),
                        title: Text(u['display_name'] as String),
                        subtitle: Text('@${u['username']}'),
                        onChanged: (v) => setState(() => v == true ? _selected[id] = u : _selected.remove(id)),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _creating ? null : _create,
        child: _creating
            ? const CircularProgressIndicator(color: Colors.white)
            : const Icon(Icons.check),
      ),
    );
  }
}
