import 'package:sentry_flutter/sentry_flutter.dart';
import '../config/environment.dart';

/// Monitoreo de errores (GlitchTip). Sin DSN queda inactivo.
class GlitchTip {
  static bool get activo => Environment.glitchtipDsn.isNotEmpty;

  static Future<void> iniciar(Future<void> Function() appRunner) async {
    if (!activo) return appRunner();
    await SentryFlutter.init((o) {
      o.dsn = Environment.glitchtipDsn;
      o.environment = Environment.glitchtipEnv;
      o.sendDefaultPii = false;
      o.tracesSampleRate = 0;
      o.attachScreenshot = false;
      o.attachViewHierarchy = false;
      // Sin red es normal en la app (modo offline): no es un error.
      o.beforeSend = (event, hint) {
        final tipo = event.throwable.runtimeType.toString();
        if (tipo == 'SocketException' || tipo == 'HandshakeException') return null;
        return event;
      };
    }, appRunner: appRunner);
  }

  static void fijarUsuario(String? id) {
    if (!activo || id == null || id.isEmpty) return;
    Sentry.configureScope((s) => s.setUser(SentryUser(id: id)));
  }

  static void limpiarUsuario() {
    if (!activo) return;
    Sentry.configureScope((s) => s.setUser(null));
  }

  static void reportarError(Object error, StackTrace? stack, {String? operacion}) {
    if (!activo) return;
    Sentry.captureException(
      error,
      stackTrace: stack,
      withScope: (scope) {
        scope.setTag('origen', 'APP');
        if (operacion != null) scope.setTag('operacion', operacion);
      },
    );
  }

  /// Falla del servidor (5xx), agrupada por método + ruta.
  static void reportarFalloApi(String metodo, String ruta, int status) {
    if (!activo) return;
    final limpia = ruta.split('?').first.replaceAll(RegExp(r'/\d+'), '/:id');
    Sentry.captureMessage(
      'API $status: $metodo $limpia',
      level: SentryLevel.error,
      withScope: (scope) {
        scope.setTag('origen', 'API');
        scope.setTag('operacion', '$metodo $limpia');
        scope.fingerprint = ['api', metodo, limpia, '$status'];
      },
    );
  }
}
