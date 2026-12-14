import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final supabase = Supabase.instance.client;
String get myId => supabase.auth.currentUser!.id;

const _months = ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz',
  'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
const _days = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

String hhmm(DateTime t) => DateFormat('HH:mm').format(t.toLocal());

/// Sohbet listesindeki zaman: bugün ise saat, dün ise "Dün", bu hafta ise gün adı, yoksa tarih.
String listTime(DateTime t) {
  final l = t.toLocal();
  final now = DateTime.now();
  if (_sameDay(l, now)) return hhmm(l);
  if (_sameDay(l, now.subtract(const Duration(days: 1)))) return 'Dün';
  if (now.difference(l).inDays < 7) return _days[l.weekday - 1];
  return DateFormat('dd.MM.yyyy').format(l);
}

/// Mesajlar arasındaki gün ayırıcısı.
String dayLabel(DateTime t) {
  final l = t.toLocal();
  final now = DateTime.now();
  if (_sameDay(l, now)) return 'Bugün';
  if (_sameDay(l, now.subtract(const Duration(days: 1)))) return 'Dün';
  return '${l.day} ${_months[l.month - 1]} ${l.year}';
}

String lastSeenText(DateTime t) {
  final l = t.toLocal();
  final now = DateTime.now();
  if (_sameDay(l, now)) return 'son görülme bugün ${hhmm(l)}';
  if (_sameDay(l, now.subtract(const Duration(days: 1)))) return 'son görülme dün ${hhmm(l)}';
  return 'son görülme ${DateFormat('dd.MM.yyyy').format(l)}';
}

bool isSameDay(DateTime a, DateTime b) => _sameDay(a.toLocal(), b.toLocal());
