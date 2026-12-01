import 'package:flutter_test/flutter_test.dart';
import 'package:lacarretamovil/core/services/glitchtip_service.dart';

void main() {
  // Sin GLITCHTIP_DSN (como en los tests) todo queda inactivo y no debe fallar.
  test('GlitchTip queda inactivo sin DSN', () {
    expect(GlitchTip.activo, isFalse);
  });

  test('las llamadas sin DSN no lanzan', () async {
    var arranco = false;
    await GlitchTip.iniciar(() async => arranco = true);
    expect(arranco, isTrue);
    GlitchTip.fijarUsuario('7');
    GlitchTip.limpiarUsuario();
    GlitchTip.reportarError(Exception('x'), StackTrace.current, operacion: 'prueba');
    GlitchTip.reportarFalloApi('GET', '/pedidos/12?x=1', 500);
  });
}
