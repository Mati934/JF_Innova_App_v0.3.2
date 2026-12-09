// Reglas de duplicados de los datos maestros (centros, contratistas y embarcaciones), iguales a los índices únicos de
// Supabase pero sin distinguir mayúsculas ni espacios:
//   centros (area_id, nombre) · contratistas (nombre) y (rut) · embarcaciones (nombre, contratista_id) y (matricula).

import 'package:supabase_flutter/supabase_flutter.dart';

/// Nombre comparable: sin mayúsculas, espacios repetidos ni punto final ("Redmar Ltda." == "REDMAR  LTDA").
String claveNombre(String? nombre) => (nombre ?? '')
    .trim()
    .toLowerCase()
    .replaceAll(RegExp(r'\s+'), ' ')
    .replaceAll(RegExp(r'\.+$'), '');

String _claveLibre(String? v) =>
    (v ?? '').replaceAll(RegExp(r'[.\-\s]'), '').toLowerCase();

/// Conflicto encontrado: el registro que ya existe, el motivo para mostrar y si es el mismo registro lógico (mismo
/// nombre en el mismo padre) o solo comparte un dato que debe ser único (RUT o matrícula).
typedef DuplicadoMaestro = ({
  Map<String, dynamic> existente,
  String motivo,
  bool mismoRegistro,
});

/// Busca en [existentes] un registro que choque con [datos] según las reglas de [tabla]. [excluirId] es el propio
/// registro cuando se edita. El choque de nombre gana sobre el de RUT o matrícula.
DuplicadoMaestro? buscarDuplicado(
  String tabla,
  List<Map<String, dynamic>> existentes,
  Map<String, dynamic> datos, {
  String? excluirId,
}) {
  final candidatos = [
    for (final e in existentes)
      if (excluirId == null || e['id'] != excluirId) e,
  ];
  final nombre = claveNombre(datos['nombre'] as String?);

  // 1. Mismo nombre en el mismo padre: es el mismo registro.
  if (nombre.isNotEmpty) {
    for (final e in candidatos) {
      if (claveNombre(e['nombre'] as String?) != nombre) continue;
      final nombreE = e['nombre'] as String? ?? '';
      switch (tabla) {
        case 'centros' when e['area_id'] == datos['area_id']:
          return (
            existente: e,
            motivo: 'Ya existe el centro "$nombreE" en esa área.',
            mismoRegistro: true,
          );
        case 'contratistas':
          return (
            existente: e,
            motivo: 'Ya existe el contratista "$nombreE".',
            mismoRegistro: true,
          );
        case 'embarcaciones'
            when e['contratista_id'] == datos['contratista_id']:
          return (
            existente: e,
            motivo: 'Ya existe la embarcación "$nombreE" en ese contratista.',
            mismoRegistro: true,
          );
      }
    }
  }

  // 2. Dato único repetido con otro nombre: choca, pero no se asume que sea el mismo.
  final (campo, motivo) = switch (tabla) {
    'contratistas' => ('rut', 'Ese RUT ya es del contratista'),
    'embarcaciones' => ('matricula', 'Esa matrícula ya es de la embarcación'),
    _ => ('', ''),
  };
  if (campo.isEmpty) return null;
  final valor = _claveLibre(datos[campo] as String?);
  if (valor.isEmpty || valor.startsWith('pendiente')) return null;
  for (final e in candidatos) {
    if (_claveLibre(e[campo] as String?) == valor) {
      return (
        existente: e,
        motivo: '$motivo "${e['nombre'] ?? ''}".',
        mismoRegistro: false,
      );
    }
  }
  return null;
}

/// Error de índice único (Postgres 23505).
bool esErrorDuplicado(Object e) {
  if (e is PostgrestException) return e.code == '23505';
  final msg = e.toString().toLowerCase();
  return msg.contains('23505') ||
      msg.contains('duplicate key') ||
      msg.contains('unique constraint');
}

/// Error de llave foránea (el registro está en uso o el padre no existe).
bool esErrorEnUso(Object e) {
  if (e is PostgrestException) return e.code == '23503';
  return e.toString().contains('23503');
}

/// Sin conexión o servidor que no responde: tiene sentido guardar y subir después.
bool esErrorDeRed(Object e) {
  if (e is PostgrestException) return false;
  final msg = e.toString().toLowerCase();
  return msg.contains('socket') ||
      msg.contains('connection') ||
      msg.contains('timeout') ||
      msg.contains('network') ||
      msg.contains('host') ||
      msg.contains('handshake') ||
      msg.contains('clientexception');
}
