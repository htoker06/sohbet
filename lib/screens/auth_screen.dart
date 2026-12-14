import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../theme.dart';
import '../utils.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _username = TextEditingController();
  final _name = TextEditingController();
  bool _isSignUp = false;
  bool _loading = false;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      if (_isSignUp) {
        final username = _username.text.trim().toLowerCase();
        final available = await supabase.rpc('username_available', params: {'p_username': username});
        if (available == false) throw const AuthException('Bu kullanıcı adı alınmış.');
        final res = await supabase.auth.signUp(
          email: _email.text.trim(),
          password: _password.text,
          data: {'username': username, 'display_name': _name.text.trim()},
        );
        if (res.session == null && mounted) {
          _show('Kayıt tamam! E-postana gelen bağlantıyla hesabını onayla, sonra giriş yap.');
          setState(() => _isSignUp = false);
        }
      } else {
        await supabase.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
      }
    } on AuthException catch (e) {
      _show(_translate(e.message));
    } catch (e) {
      _show('Bir hata oluştu: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _translate(String m) {
    if (m.contains('Invalid login')) return 'E-posta veya şifre hatalı.';
    if (m.contains('already registered')) return 'Bu e-posta zaten kayıtlı.';
    if (m.contains('Database error')) return 'Kayıt yapılamadı, farklı bir kullanıcı adı dene.';
    if (m.contains('Email not confirmed')) return 'E-posta adresin henüz onaylanmamış.';
    return m;
  }

  void _show(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.chat_rounded, size: 88, color: AppColors.accent),
                  const SizedBox(height: 12),
                  const Text('Sohbet',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: AppColors.primary)),
                  const SizedBox(height: 8),
                  Text(_isSignUp ? 'Yeni hesap oluştur' : 'Hesabına giriş yap',
                      textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
                  const SizedBox(height: 32),
                  if (_isSignUp) ...[
                    TextFormField(
                      controller: _name,
                      decoration: const InputDecoration(labelText: 'Adın', prefixIcon: Icon(Icons.badge_outlined)),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Adını yaz' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _username,
                      decoration: const InputDecoration(
                          labelText: 'Kullanıcı adı', prefixIcon: Icon(Icons.alternate_email),
                          helperText: 'küçük harf, rakam ve _ (3-20 karakter)'),
                      validator: (v) => RegExp(r'^[a-z0-9_]{3,20}$').hasMatch((v ?? '').trim().toLowerCase())
                          ? null
                          : 'Geçersiz kullanıcı adı',
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'E-posta', prefixIcon: Icon(Icons.email_outlined)),
                    validator: (v) => (v != null && v.contains('@')) ? null : 'Geçerli bir e-posta yaz',
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Şifre', prefixIcon: Icon(Icons.lock_outline)),
                    validator: (v) => (v != null && v.length >= 6) ? null : 'En az 6 karakter',
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _loading ? null : _submit,
                    style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary, padding: const EdgeInsets.symmetric(vertical: 16)),
                    child: _loading
                        ? const SizedBox(width: 20, height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(_isSignUp ? 'Kayıt ol' : 'Giriş yap'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _isSignUp = !_isSignUp),
                    child: Text(_isSignUp ? 'Zaten hesabın var mı? Giriş yap' : 'Hesabın yok mu? Kayıt ol'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
