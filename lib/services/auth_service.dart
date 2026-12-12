import 'package:supabase_flutter/supabase_flutter.dart';

/// Kimlik doğrulama işlemleri için tek giriş noktası.
/// Ekranlar Supabase'e doğrudan bağlanmaz; sağlayıcı değişirse yalnızca
/// bu dosya değişir.
class AuthService {
  AuthService._();
  static final AuthService instance = AuthService._();

  GoTrueClient get _auth => Supabase.instance.client.auth;

  User? get currentUser => _auth.currentUser;
  String? get uid => _auth.currentUser?.id;

  /// Görünen ad: kayıtta `display_name` metadata alanına yazılır.
  String get displayName {
    final v = currentUser?.userMetadata?['display_name'];
    return (v is String) ? v.trim() : '';
  }

  /// Oturum açık mı? (başlangıç değeri + sonraki değişiklikler)
  Stream<bool> get signedInStream async* {
    yield _auth.currentSession != null;
    yield* _auth.onAuthStateChange.map((s) => s.session != null);
  }

  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithPassword(email: email, password: password);
  }

  /// true: oturum hemen açıldı. false: e-posta doğrulaması bekleniyor.
  Future<bool> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final res = await _auth.signUp(
      email: email,
      password: password,
      data: {'display_name': name},
    );
    return res.session != null;
  }

  Future<void> signOut() => _auth.signOut();

  String readableError(Object e) {
    if (e is AuthException) {
      switch (e.code) {
        case 'invalid_credentials':
          return 'E-posta/şifre hatalı.';
        case 'email_not_confirmed':
          return 'E-posta adresin henüz doğrulanmadı. Gelen kutunu kontrol et.';
        case 'user_already_exists':
        case 'email_exists':
          return 'Bu e-posta zaten kayıtlı.';
        case 'weak_password':
          return 'Şifre çok zayıf. Daha uzun ve tahmin edilmesi zor bir şifre dene.';
        case 'validation_failed':
        case 'email_address_invalid':
          return 'E-posta formatı hatalı.';
        case 'over_request_rate_limit':
        case 'over_email_send_rate_limit':
          return 'Çok fazla deneme yapıldı. Biraz sonra tekrar deneyin.';
      }
      return e.message;
    }
    return 'Beklenmeyen bir hata oluştu.';
  }
}
