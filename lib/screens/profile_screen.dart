import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../utils.dart';
import '../widgets/avatar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _name = TextEditingController();
  final _about = TextEditingController();
  String? _avatarUrl;
  String _username = '';
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await supabase.from('profiles').select().eq('id', myId).single();
    if (!mounted) return;
    setState(() {
      _name.text = p['display_name'] as String;
      _about.text = p['about'] as String;
      _avatarUrl = p['avatar_url'] as String?;
      _username = p['username'] as String;
      _loading = false;
    });
  }

  Future<void> _pickAvatar() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 512, imageQuality: 85);
    if (picked == null) return;
    setState(() => _saving = true);
    try {
      final path = '$myId/avatar_${DateTime.now().millisecondsSinceEpoch}.jpg';
      await supabase.storage
          .from('media')
          .uploadBinary(path, await picked.readAsBytes(), fileOptions: const FileOptions(contentType: 'image/jpeg'));
      final url = supabase.storage.from('media').getPublicUrl(path);
      await supabase.from('profiles').update({'avatar_url': url}).eq('id', myId);
      setState(() => _avatarUrl = url);
    } catch (e) {
      _snack('Fotoğraf yüklenemedi: $e');
    }
    if (mounted) setState(() => _saving = false);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) return _snack('İsim boş olamaz');
    setState(() => _saving = true);
    try {
      await supabase
          .from('profiles')
          .update({'display_name': _name.text.trim(), 'about': _about.text.trim()}).eq('id', myId);
      _snack('Kaydedildi');
    } catch (e) {
      _snack('Kaydedilemedi: $e');
    }
    if (mounted) setState(() => _saving = false);
  }

  void _snack(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: Stack(
                    children: [
                      Avatar(url: _avatarUrl, radius: 64),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: CircleAvatar(
                          backgroundColor: AppColors.accent,
                          child: IconButton(
                            icon: const Icon(Icons.camera_alt, color: Colors.white, size: 20),
                            onPressed: _saving ? null : _pickAvatar,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Center(child: Text('@$_username', style: const TextStyle(color: AppColors.muted))),
                const SizedBox(height: 24),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Adın', prefixIcon: Icon(Icons.person)),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _about,
                  maxLength: 140,
                  decoration: const InputDecoration(labelText: 'Hakkında', prefixIcon: Icon(Icons.info_outline)),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: const Text('Kaydet'),
                ),
              ],
            ),
    );
  }
}
