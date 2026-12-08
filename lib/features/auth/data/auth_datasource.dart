import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/network/api_client.dart';
import '../domain/user_model.dart';

class AuthDatasource {
  final ApiClient apiClient;
  final _storage = const FlutterSecureStorage();

  AuthDatasource({required this.apiClient});

  Future<dynamic> login(String username, String password) async {
    try {
      // El token de dispositivo sobrevive al logout y al refresh; el trust_token (scope refresh) se revoca al rotar.
      final trustToken = await _storage.read(key: 'device_token') ?? await _storage.read(key: 'trust_token');

      final response = await apiClient.dio.post(
        '/usuarios/login',
        data: {
          'identifier': username,
          'contrasena': password,
          'trustToken': trustToken,
        },
      );

      final data = response.data;
      if (data is Map && data['status'] == '2fa_required') {
        return {
          'status': '2fa_required',
          'userId': data['userId'] as int,
          'maskedPhone': data['maskedPhone'] as String,
        };
      }

      final accessToken = data['token'] as String;
      final refreshToken = data['refresh_token'] as String? ?? data['refreshToken'] as String;
      final userJson = data['usuario'] as Map<String, dynamic>;
      
      final user = UserModel.fromJson(userJson);

      // Guardar tokens y datos de forma segura
      await _storage.write(key: 'access_token', value: accessToken);
      await _storage.write(key: 'refresh_token', value: refreshToken);
      await _storage.write(key: 'user_id', value: user.id.toString());
      await _storage.write(key: 'user_name', value: user.nombre);
      await _storage.write(key: 'user_role_id', value: user.roleId.toString());

      final newTrustToken = data['trustToken'] ?? data['trust_token'];
      if (newTrustToken != null) {
        await _storage.write(key: 'trust_token', value: newTrustToken);
      }
      final deviceToken = data['deviceToken'];
      if (deviceToken != null) {
        await _storage.write(key: 'device_token', value: deviceToken as String);
      }

      // Guardar rutas del usuario
      final rutas = userJson['rutas'] as List<dynamic>? ?? [];
      final rutaIds = rutas.map((r) => r['id'].toString()).join(',');
      await _storage.write(key: 'user_routes', value: rutaIds);

      // Guardar pais del usuario
      final userPaisId = userJson['paisId'] ?? 0;
      await _storage.write(key: 'user_pais_id', value: userPaisId.toString());

      // Obtener y persistir permisos de módulos y opciones
      try {
        final permissionsResponse = await apiClient.dio.get(
          '/asignarRMOP/modulosPermisos/${user.id}',
          options: Options(
            headers: {
              'Authorization': 'Bearer $accessToken',
            },
          ),
        );
        await _storage.write(
          key: 'user_permissions',
          value: jsonEncode(permissionsResponse.data),
        );
      } catch (e) {
        await _storage.write(key: 'user_permissions', value: '[]');
      }

      return user;
    } on DioException catch (e) {
      final errorMessage = e.response?.data['error'] ?? 'Error de conexión';
      throw Exception(errorMessage);
    }
  }

  Future<UserModel> verifyLogin2FA(int userId, String code) async {
    try {
      final response = await apiClient.dio.post(
        '/usuarios/verify-login',
        data: {
          'userId': userId,
          'code': code,
        },
      );

      return await _guardarSesion(response.data);
    } on DioException catch (e) {
      final errorMessage = e.response?.data['error'] ?? 'Error de conexión';
      throw Exception(errorMessage);
    }
  }

  // El idToken lo valida el backend contra Google; si el correo no existe crea la cuenta pendiente de aprobación.
  Future<UserModel> loginConGoogle(String idToken, {int? paisId}) async {
    try {
      final response = await apiClient.dio.post(
        '/usuarios/login-google',
        data: {
          'idToken': idToken,
          'paisId': ?paisId,
        },
      );
      return await _guardarSesion(response.data);
    } on DioException catch (e) {
      final errorMessage = e.response?.data['error'] ?? 'Error de conexión';
      throw Exception(errorMessage);
    }
  }

  // Guarda tokens, datos del usuario y permisos de una respuesta de login exitosa.
  Future<UserModel> _guardarSesion(dynamic data) async {
    final accessToken = data['token'] as String;
    final refreshToken = data['refresh_token'] as String? ?? data['refreshToken'] as String;
    final userJson = data['usuario'] as Map<String, dynamic>;
    
    final user = UserModel.fromJson(userJson);

    // Guardar tokens y datos de forma segura
    await _storage.write(key: 'access_token', value: accessToken);
    await _storage.write(key: 'refresh_token', value: refreshToken);
    await _storage.write(key: 'user_id', value: user.id.toString());
    await _storage.write(key: 'user_name', value: user.nombre);
    await _storage.write(key: 'user_role_id', value: user.roleId.toString());

    final newTrustToken = data['trustToken'] ?? data['trust_token'];
    if (newTrustToken != null) {
      await _storage.write(key: 'trust_token', value: newTrustToken);
    }
    final deviceToken = data['deviceToken'];
    if (deviceToken != null) {
      await _storage.write(key: 'device_token', value: deviceToken as String);
    }

    // Guardar rutas del usuario
    final rutas = userJson['rutas'] as List<dynamic>? ?? [];
    final rutaIds = rutas.map((r) => r['id'].toString()).join(',');
    await _storage.write(key: 'user_routes', value: rutaIds);

    // Guardar pais del usuario
    final userPaisId = userJson['paisId'] ?? 0;
    await _storage.write(key: 'user_pais_id', value: userPaisId.toString());

    // Obtener y persistir permisos de módulos y opciones
    try {
      final permissionsResponse = await apiClient.dio.get(
        '/asignarRMOP/modulosPermisos/${user.id}',
        options: Options(
          headers: {
            'Authorization': 'Bearer $accessToken',
          },
        ),
      );
      await _storage.write(
        key: 'user_permissions',
        value: jsonEncode(permissionsResponse.data),
      );
    } catch (e) {
      await _storage.write(key: 'user_permissions', value: '[]');
    }

    return user;
  }

  Future<void> logout() async {
    final accessToken = await _storage.read(key: 'access_token');
    final trustToken = await _storage.read(key: 'trust_token');

    if (accessToken != null) {
      try {
        await apiClient.dio.post(
          '/usuarios/logout',
          data: {'trustToken': trustToken},
          options: Options(headers: {'Authorization': 'Bearer $accessToken'}),
        );
      } catch (_) {
        // Best-effort: si el backend no responde, igual cerramos sesión localmente.
      }
    }

    await _storage.delete(key: 'access_token');
    await _storage.delete(key: 'refresh_token');
    await _storage.delete(key: 'trust_token');
    await _storage.delete(key: 'user_id');
    await _storage.delete(key: 'user_name');
    await _storage.delete(key: 'user_role_id');
    await _storage.delete(key: 'user_routes');
    await _storage.delete(key: 'user_pais_id');
    await _storage.delete(key: 'user_permissions');
  }
}
