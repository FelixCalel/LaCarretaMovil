
class Environment {
  static const String apiUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: '',
  );

  static const String glitchtipDsn = String.fromEnvironment('GLITCHTIP_DSN', defaultValue: '');
  static const String glitchtipEnv = String.fromEnvironment('GLITCHTIP_ENV', defaultValue: 'production');

  static String get apiBaseUrl {
    if (apiUrl.isEmpty) {
      throw Exception(
        '⚠️ ERROR CRÍTICO: No se encontró la URL del servidor. '
        'Asegúrate de ejecutar o compilar la app pasando el archivo de variables: '
        '--dart-define-from-file=env.json',
      );
    }
    
    return apiUrl;
  }
}
