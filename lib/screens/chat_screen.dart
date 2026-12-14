import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../presence.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets/avatar.dart';

class Message {
  Message.fromMap(Map<String, dynamic> m)
      : id = (m['id'] as num).toInt(),
        senderId = m['sender_id'] as String,
        content = m['content'] as String?,
        imageUrl = m['image_url'] as String?,
        createdAt = DateTime.parse(m['created_at'] as String);

  final int id;
  final String senderId;
  final String? content;
  final String? imageUrl;
  final DateTime createdAt;
}

class Member {
  Member(this.id, this.name, this.lastReadAt, this.lastSeen);
  final String id;
  final String name;
  DateTime lastReadAt;
  final DateTime? lastSeen;
}

class ChatScreen extends StatefulWidget {
  const ChatScreen({
    super.key,
    required this.chatId,
    required this.title,
    this.avatarUrl,
    this.isGroup = false,
    this.otherUserId,
  });

  final String chatId;
  final String title;
  final String? avatarUrl;
  final bool isGroup;
  final String? otherUserId;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final List<Message> _messages = [];
  final Map<String, Member> _members = {};
  final Map<String, Timer> _typing = {};
  RealtimeChannel? _channel;
  DateTime _lastTypingSent = DateTime(2000);
  bool _loading = true;
  bool _uploading = false;

  static const _groupColors = [
    Color(0xFF1FA855), Color(0xFFE5585D), Color(0xFF7F66FF), Color(0xFFD76B00),
    Color(0xFF0A83C5), Color(0xFFC4532D), Color(0xFF8E5B9B), Color(0xFF02A698),
  ];

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
    _init();
  }

  @override
  void dispose() {
    if (_channel != null) supabase.removeChannel(_channel!);
    for (final t in _typing.values) {
      t.cancel();
    }
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final members = await supabase
          .from('chat_members')
          .select('user_id, last_read_at, profiles(display_name, last_seen)')
          .eq('chat_id', widget.chatId);
      for (final m in members) {
        final p = m['profiles'] as Map<String, dynamic>?;
        _members[m['user_id'] as String] = Member(
          m['user_id'] as String,
          (p?['display_name'] as String?) ?? 'Kullanıcı',
          DateTime.parse(m['last_read_at'] as String),
          p?['last_seen'] == null ? null : DateTime.parse(p!['last_seen'] as String),
        );
      }

      final rows = await supabase
          .from('messages')
          .select()
          .eq('chat_id', widget.chatId)
          .order('created_at', ascending: false)
          .limit(300);
      _messages.addAll(rows.reversed.map(Message.fromMap));
    } catch (e) {
      _snack('Mesajlar yüklenemedi: $e');
    }
    if (mounted) setState(() => _loading = false);
    _subscribe();
    _markRead();
  }

  void _subscribe() {
    _channel = supabase
        .channel('chat-${widget.chatId}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'chat_id', value: widget.chatId),
          callback: (p) {
            final m = Message.fromMap(p.newRecord);
            _addMessage(m);
            if (m.senderId != myId) {
              _typing.remove(m.senderId)?.cancel();
              _markRead();
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.delete,
          schema: 'public',
          table: 'messages',
          callback: (p) {
            final id = p.oldRecord['id'];
            if (!mounted) return;
            setState(() => _messages.removeWhere((m) => m.id == id));
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'chat_members',
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'chat_id', value: widget.chatId),
          callback: (p) {
            final member = _members[p.newRecord['user_id']];
            if (member == null || !mounted) return;
            setState(() => member.lastReadAt = DateTime.parse(p.newRecord['last_read_at'] as String));
          },
        )
        .onBroadcast(
          event: 'typing',
          callback: (payload) {
            final uid = payload['user_id'] as String?;
            if (uid == null || uid == myId || !mounted) return;
            _typing[uid]?.cancel();
            setState(() {
              _typing[uid] = Timer(const Duration(seconds: 3), () {
                if (mounted) setState(() => _typing.remove(uid));
              });
            });
          },
        )
        .subscribe();
  }

  void _addMessage(Message m) {
    if (!mounted || _messages.any((x) => x.id == m.id)) return;
    setState(() => _messages.add(m));
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _markRead() async {
    try {
      await supabase.rpc('mark_read', params: {'p_chat': widget.chatId});
    } catch (_) {}
  }

  void _onTyping() {
    final now = DateTime.now();
    if (now.difference(_lastTypingSent).inSeconds < 2) return;
    _lastTypingSent = now;
    _channel?.sendBroadcastMessage(event: 'typing', payload: {'user_id': myId});
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _text.clear();
    await _insert({'content': text});
  }

  Future<void> _insert(Map<String, dynamic> data) async {
    try {
      final row = await supabase
          .from('messages')
          .insert({...data, 'chat_id': widget.chatId, 'sender_id': myId})
          .select()
          .single();
      _addMessage(Message.fromMap(row));
    } catch (e) {
      _snack('Mesaj gönderilemedi: $e');
    }
  }

  Future<void> _sendImage(ImageSource source) async {
    final picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
    if (picked == null) return;
    setState(() => _uploading = true);
    try {
      final bytes = await picked.readAsBytes();
      final path = '$myId/${DateTime.now().millisecondsSinceEpoch}.jpg';
      await supabase.storage
          .from('media')
          .uploadBinary(path, bytes, fileOptions: const FileOptions(contentType: 'image/jpeg'));
      final url = supabase.storage.from('media').getPublicUrl(path);
      final caption = _text.text.trim();
      _text.clear();
      await _insert({'image_url': url, if (caption.isNotEmpty) 'content': caption});
    } catch (e) {
      _snack('Fotoğraf gönderilemedi: $e');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _pickSource() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(children: [
          ListTile(
            leading: const Icon(Icons.photo_camera, color: AppColors.primary),
            title: const Text('Kamera'),
            onTap: () {
              Navigator.pop(context);
              _sendImage(ImageSource.camera);
            },
          ),
          ListTile(
            leading: const Icon(Icons.photo_library, color: AppColors.primary),
            title: const Text('Galeri'),
            onTap: () {
              Navigator.pop(context);
              _sendImage(ImageSource.gallery);
            },
          ),
        ]),
      ),
    );
  }

  Future<void> _confirmDelete(Message m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Mesaj silinsin mi?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Herkesten sil')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await supabase.from('messages').delete().eq('id', m.id);
      setState(() => _messages.removeWhere((x) => x.id == m.id));
    } catch (e) {
      _snack('Silinemedi: $e');
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Mesajı (benden başka) herkes okudu mu?
  bool _isRead(Message m) {
    final others = _members.values.where((x) => x.id != myId);
    return others.isNotEmpty && others.every((x) => !x.lastReadAt.isBefore(m.createdAt));
  }

  Color _nameColor(String uid) => _groupColors[uid.hashCode.abs() % _groupColors.length];

  String _subtitle(Set<String> online) {
    final typers = _typing.keys.map((id) => _members[id]?.name ?? '').where((n) => n.isNotEmpty).toList();
    if (widget.isGroup) {
      if (typers.isNotEmpty) return '${typers.join(', ')} yazıyor...';
      final names = _members.values.map((m) => m.id == myId ? 'Sen' : m.name).toList();
      return names.join(', ');
    }
    if (typers.isNotEmpty) return 'yazıyor...';
    if (widget.otherUserId != null && online.contains(widget.otherUserId)) return 'çevrimiçi';
    final seen = _members[widget.otherUserId]?.lastSeen;
    return seen == null ? '' : lastSeenText(seen);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.chatBg,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Avatar(url: widget.avatarUrl, isGroup: widget.isGroup, radius: 18),
            const SizedBox(width: 10),
            Expanded(
              child: ValueListenableBuilder<Set<String>>(
                valueListenable: OnlineStatus.instance.online,
                builder: (_, online, _) {
                  final sub = _subtitle(online);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                      if (sub.isNotEmpty)
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, color: Colors.white70)),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    controller: _scroll,
                    reverse: true,
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final idx = _messages.length - 1 - i;
                      final m = _messages[idx];
                      final prev = idx > 0 ? _messages[idx - 1] : null;
                      final showDay = prev == null || !isSameDay(prev.createdAt, m.createdAt);
                      final firstOfRun = prev == null || prev.senderId != m.senderId || showDay;
                      return Column(
                        children: [
                          if (showDay) _DayChip(dayLabel(m.createdAt)),
                          _bubble(m, firstOfRun),
                        ],
                      );
                    },
                  ),
          ),
          if (_uploading) const LinearProgressIndicator(color: AppColors.accent),
          _composer(),
        ],
      ),
    );
  }

  Widget _bubble(Message m, bool firstOfRun) {
    final mine = m.senderId == myId;
    final maxW = MediaQuery.of(context).size.width * 0.78;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: mine ? () => _confirmDelete(m) : null,
        child: Container(
          constraints: BoxConstraints(maxWidth: maxW),
          margin: EdgeInsets.only(top: firstOfRun ? 6 : 2),
          padding: EdgeInsets.all(m.imageUrl != null ? 4 : 0),
          decoration: BoxDecoration(
            color: mine ? AppColors.outBubble : AppColors.inBubble,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(!mine && firstOfRun ? 0 : 10),
              topRight: Radius.circular(mine && firstOfRun ? 0 : 10),
              bottomLeft: const Radius.circular(10),
              bottomRight: const Radius.circular(10),
            ),
            boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 1, offset: Offset(0, 1))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isGroup && !mine && firstOfRun)
                Padding(
                  padding: EdgeInsets.fromLTRB(m.imageUrl != null ? 4 : 8, 4, 8, 0),
                  child: Text(_members[m.senderId]?.name ?? 'Kullanıcı',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _nameColor(m.senderId))),
                ),
              if (m.imageUrl != null)
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => _ImageViewer(m.imageUrl!))),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: CachedNetworkImage(
                      imageUrl: m.imageUrl!,
                      width: maxW,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => const SizedBox(
                          height: 200, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                      errorWidget: (_, _, _) => const SizedBox(height: 120, child: Icon(Icons.broken_image)),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
                child: Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  children: [
                    if (m.content != null && m.content!.isNotEmpty)
                      Text(m.content!, style: const TextStyle(fontSize: 15.5)),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(hhmm(m.createdAt), style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                        if (mine) ...[
                          const SizedBox(width: 3),
                          _isRead(m)
                              ? const Icon(Icons.done_all, size: 16, color: AppColors.readTick)
                              : const Icon(Icons.done, size: 16, color: AppColors.muted),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _composer() {
    final hasText = _text.text.trim().isNotEmpty;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(26)),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const SizedBox(width: 16),
                    Expanded(
                      child: TextField(
                        controller: _text,
                        minLines: 1,
                        maxLines: 6,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (_) => _onTyping(),
                        decoration: const InputDecoration(
                          hintText: 'Mesaj',
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.camera_alt, color: AppColors.muted),
                      onPressed: _uploading ? null : _pickSource,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 50,
              height: 50,
              child: FloatingActionButton(
                heroTag: null,
                elevation: 1,
                backgroundColor: AppColors.primary,
                onPressed: hasText ? _send : _pickSource,
                child: Icon(hasText ? Icons.send : Icons.photo, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(color: const Color(0xFFFFFFFF), borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
    );
  }
}

class _ImageViewer extends StatelessWidget {
  const _ImageViewer(this.url);
  final String url;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black),
      body: Center(child: InteractiveViewer(child: CachedNetworkImage(imageUrl: url))),
    );
  }
}
