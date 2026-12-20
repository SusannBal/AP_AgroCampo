import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'inspector_intent.dart';
import 'inspector_state.dart';

/// Controller / Store del patrón MVI: único componente autorizado para tocar
/// hardware nativo (cámara, micrófono), persistencia local y permisos. Recibe
/// [InspectorIntent]s desde la View mediante [dispatch] y emite un nuevo
/// [InspectorState] inmutable a través de [ValueNotifier].
class InspectorController extends ValueNotifier<InspectorState> {
  InspectorController() : super(const InspectorState());

  static const _keyObservacion = 'agrocampo_observacion';
  static const _keyRutaFoto = 'agrocampo_ruta_foto';
  static const _keyRutaAudio = 'agrocampo_ruta_audio';

  final ImagePicker _imagePicker = ImagePicker();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();

  /// Punto único de entrada: traduce cada Intent del usuario en una
  /// transición de estado. La View nunca llama directamente a los plugins.
  Future<void> dispatch(InspectorIntent intent) async {
    switch (intent) {
      case CargarEstadoGuardadoIntent():
        await _cargarEstadoGuardado();
      case VerificarYSolicitarPermisosIntent():
        await _verificarYSolicitarPermisos();
      case AbrirAjustesSistemaIntent():
        await _abrirAjustesSistema();
      case CapturarFotoCampoIntent():
        await _capturarFotoCampo();
      case IniciarGrabacionVozIntent():
        await _iniciarGrabacionVoz();
      case DetenerGrabacionVozIntent():
        await _detenerGrabacionVoz();
      case ReproducirAudioIntent():
        await _reproducirAudio();
      case ActualizarObservacionIntent():
        value = value.copyWith(
          observacionCampo: intent.texto,
          datosPersistidos: intent.texto.isNotEmpty ||
              value.rutaFoto != null ||
              value.rutaAudio != null,
          limpiarError: true,
        );
        await _guardarEstadoLocal();
      case LimpiarReporteIntent():
        await _limpiarReporte();
      case SincronizarReporteIntent():
        await _sincronizarReporte();
    }
  }

  Future<void> _cargarEstadoGuardado() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final observacion = prefs.getString(_keyObservacion) ?? '';
      final rutaFotoGuardada = prefs.getString(_keyRutaFoto);
      final rutaAudioGuardada = prefs.getString(_keyRutaAudio);

      final fotoValida =
          rutaFotoGuardada != null && File(rutaFotoGuardada).existsSync()
              ? rutaFotoGuardada
              : null;
      final audioValido =
          rutaAudioGuardada != null && File(rutaAudioGuardada).existsSync()
              ? rutaAudioGuardada
              : null;

      final hayDatos =
          observacion.isNotEmpty || fotoValida != null || audioValido != null;

      value = value.copyWith(
        observacionCampo: observacion,
        rutaFoto: fotoValida,
        limpiarFoto: fotoValida == null,
        rutaAudio: audioValido,
        limpiarAudio: audioValido == null,
        datosPersistidos: hayDatos,
      );
    } catch (_) {
      // En entornos sin plugin nativo (p. ej. pruebas unitarias) se ignora sin fallar.
    }
  }

  Future<void> _guardarEstadoLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyObservacion, value.observacionCampo);
      if (value.rutaFoto != null) {
        await prefs.setString(_keyRutaFoto, value.rutaFoto!);
      } else {
        await prefs.remove(_keyRutaFoto);
      }
      if (value.rutaAudio != null) {
        await prefs.setString(_keyRutaAudio, value.rutaAudio!);
      } else {
        await prefs.remove(_keyRutaAudio);
      }
    } catch (_) {
      // No interrumpe el flujo si SharedPreferences no está disponible en test.
    }
  }

  Future<void> _limpiarReporte() async {
    value = value.copyWith(
      observacionCampo: '',
      limpiarFoto: true,
      limpiarAudio: true,
      datosPersistidos: false,
      limpiarEstadoRed: true,
      limpiarError: true,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyObservacion);
      await prefs.remove(_keyRutaFoto);
      await prefs.remove(_keyRutaAudio);
    } catch (_) {}
  }

  Future<void> _sincronizarReporte() async {
    value = value.copyWith(
      verificandoRed: true,
      limpiarEstadoRed: true,
      limpiarError: true,
    );
    try {
      final resultado = await InternetAddress.lookup('example.com')
          .timeout(const Duration(seconds: 3));
      final hayConexion =
          resultado.isNotEmpty && resultado.first.rawAddress.isNotEmpty;
      value = value.copyWith(
        verificandoRed: false,
        mensajeEstadoRed: hayConexion
            ? 'Conexión activa detectada. El reporte local está listo para sincronizar.'
            : 'Sin conexión a internet. Tus datos permanecen guardados localmente.',
      );
    } on SocketException {
      value = value.copyWith(
        verificandoRed: false,
        mensajeEstadoRed:
            'Sin conexión (Modo Avión / Offline). Los datos se mantienen guardados en el teléfono.',
      );
    } on TimeoutException {
      value = value.copyWith(
        verificandoRed: false,
        mensajeEstadoRed:
            'Tiempo de espera agotado sin red. Los datos permanecen a salvo en modo local.',
      );
    } catch (error) {
      value = value.copyWith(
        verificandoRed: false,
        mensajeEstadoRed:
            'No hay red disponible ($error). Modo Offline-First activo.',
      );
    }
  }

  EstadoPermiso _mapearEstado(PermissionStatus status) {
    if (status.isGranted) return EstadoPermiso.concedido;
    if (status.isPermanentlyDenied) return EstadoPermiso.denegadoPermanente;
    return EstadoPermiso.denegado;
  }

  /// Evita que dos solicitudes de permiso corran en paralelo: Android lanza
  /// una excepción si se invoca `request()` mientras otra sigue en curso.
  Future<void>? _solicitudPermisosEnCurso;

  /// 1. Gestión completa de permisos Android (CAMERA y RECORD_AUDIO).
  Future<void> _verificarYSolicitarPermisos() {
    if (_solicitudPermisosEnCurso != null) {
      return _solicitudPermisosEnCurso!;
    }
    final solicitud = _ejecutarVerificacionPermisos();
    _solicitudPermisosEnCurso = solicitud;
    return solicitud.whenComplete(() => _solicitudPermisosEnCurso = null);
  }

  Future<void> _ejecutarVerificacionPermisos() async {
    final estadoCamaraActual = await Permission.camera.status;
    final estadoMicrofonoActual = await Permission.microphone.status;

    final pendientes = <Permission>[
      if (!estadoCamaraActual.isGranted) Permission.camera,
      if (!estadoMicrofonoActual.isGranted) Permission.microphone,
    ];

    if (pendientes.isEmpty) {
      value = value.copyWith(
        permisoCamara: _mapearEstado(estadoCamaraActual),
        permisoMicrofono: _mapearEstado(estadoMicrofonoActual),
        limpiarError: true,
      );
      return;
    }

    final resultados = await pendientes.request();

    value = value.copyWith(
      permisoCamara: _mapearEstado(
        resultados[Permission.camera] ?? estadoCamaraActual,
      ),
      permisoMicrofono: _mapearEstado(
        resultados[Permission.microphone] ?? estadoMicrofonoActual,
      ),
      limpiarError: true,
    );
  }

  Future<void> _abrirAjustesSistema() async {
    await openAppSettings();
    await _verificarYSolicitarPermisos();
  }

  /// 2. Captura de foto (CapturarFotoCampoIntent) copiando a almacenamiento
  /// persistente para sobrevivir al cierre y reinicio del teléfono.
  Future<void> _capturarFotoCampo() async {
    if (value.permisoCamara != EstadoPermiso.concedido) {
      await _verificarYSolicitarPermisos();
      if (value.permisoCamara != EstadoPermiso.concedido) {
        value = value.copyWith(
          mensajeError:
              'Se requiere el permiso de cámara para registrar evidencia fotográfica.',
        );
        return;
      }
    }

    try {
      final XFile? foto = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 75,
      );
      if (foto == null) return;

      String rutaPersistente = foto.path;
      try {
        final directorio = await getApplicationDocumentsDirectory();
        final destino =
            '${directorio.path}/foto_campo_${DateTime.now().millisecondsSinceEpoch}.jpg';
        await File(foto.path).copy(destino);
        rutaPersistente = destino;
      } catch (_) {
        // Si falla la copia, conserva la ruta devuelta por image_picker.
      }

      value = value.copyWith(
        rutaFoto: rutaPersistente,
        datosPersistidos: true,
        limpiarError: true,
      );
      await _guardarEstadoLocal();
    } catch (error) {
      value = value.copyWith(
        mensajeError: 'No se pudo capturar la fotografía: $error',
      );
    }
  }

  /// 3. Grabación de la nota de voz técnica (IniciarGrabacionVozIntent).
  Future<void> _iniciarGrabacionVoz() async {
    if (value.permisoMicrofono != EstadoPermiso.concedido) {
      await _verificarYSolicitarPermisos();
      if (value.permisoMicrofono != EstadoPermiso.concedido) {
        value = value.copyWith(
          mensajeError:
              'Se requiere el permiso de micrófono para grabar la nota de voz.',
        );
        return;
      }
    }

    try {
      if (!await _audioRecorder.hasPermission()) {
        value = value.copyWith(
          mensajeError: 'El sistema operativo bloqueó el acceso al micrófono.',
        );
        return;
      }

      final directorio = await getApplicationDocumentsDirectory();
      final ruta =
          '${directorio.path}/nota_campo_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(const RecordConfig(), path: ruta);
      value = value.copyWith(
        grabandoAudio: true,
        rutaAudio: ruta,
        limpiarError: true,
      );
    } catch (error) {
      value = value.copyWith(
        mensajeError: 'No se pudo iniciar la grabación: $error',
      );
    }
  }

  /// Detiene la grabación en curso (DetenerGrabacionVozIntent).
  Future<void> _detenerGrabacionVoz() async {
    try {
      final rutaGrabada = await _audioRecorder.stop();
      value = value.copyWith(
        grabandoAudio: false,
        rutaAudio: rutaGrabada ?? value.rutaAudio,
        datosPersistidos: true,
        limpiarError: true,
      );
      await _guardarEstadoLocal();
    } catch (error) {
      value = value.copyWith(
        grabandoAudio: false,
        mensajeError: 'No se pudo detener la grabación correctamente: $error',
      );
    }
  }

  /// Reproduce la nota de voz guardada (ReproducirAudioIntent).
  Future<void> _reproducirAudio() async {
    final ruta = value.rutaAudio;
    if (ruta == null) return;

    try {
      value = value.copyWith(reproduciendoAudio: true, limpiarError: true);
      await _audioPlayer.setFilePath(ruta);
      await _audioPlayer.play();
      await _audioPlayer.playerStateStream.firstWhere(
        (estado) => estado.processingState == ProcessingState.completed,
      );
      value = value.copyWith(reproduciendoAudio: false);
    } catch (error) {
      value = value.copyWith(
        reproduciendoAudio: false,
        mensajeError: 'No se pudo reproducir la nota de voz: $error',
      );
    }
  }

  @override
  void dispose() {
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }
}
