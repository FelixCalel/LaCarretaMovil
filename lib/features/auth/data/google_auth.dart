import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/config/environment.dart';

class GoogleAuth {
  static bool get habilitado => Environment.googleServerClientId.isNotEmpty;

  /// idToken de la cuenta elegida, o null si el usuario canceló.
  static Future<String?> obtenerIdToken() async {
    final googleSignIn = GoogleSignIn(
      scopes: ['email', 'profile'],
      serverClientId: Environment.googleServerClientId,
    );
    await googleSignIn.signOut();
    final cuenta = await googleSignIn.signIn();
    if (cuenta == null) return null;
    final idToken = (await cuenta.authentication).idToken;
    if (idToken == null) throw Exception('Google no devolvió el idToken.');
    return idToken;
  }
}
