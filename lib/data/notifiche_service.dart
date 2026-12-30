import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/nota.dart';
import '../utils/festivita_italiane.dart';

/// Gestisce la pianificazione delle notifiche locali per le note.
///
/// Strategia di pianificazione:
/// - Giorni della settimana selezionati: notifiche ricorrenti settimanali
///   (`DateTimeComponents.dayOfWeekAndTime`), massimo 7 allarmi per nota.
/// - Festività nazionali italiane (se `includiFestivi` è attivo): notifiche
///   una tantum sui prossimi 365 giorni, escludendo le festività che cadono
///   già in un giorno della settimana selezionato (niente duplicati).
///   Ad ogni avvio dell'app e al ripristino di un backup la coda viene
///   risincronizzata automaticamente.
class NotificheService {
  NotificheService._();
  static final NotificheService instance = NotificheService._();

  static const _canaleId = 'dafare_promemoria';
  static const _canaleNome = 'Promemoria impegni';
  static const _canaleDescrizione = 'Notifiche programmate per le cose da fare';
  static const _maxFestiviPerNota = 20;
  static const _orizzonteFestiviGiorni = 365;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _inizializzato = false;

  bool get _supportato => !kIsWeb && Platform.isAndroid;

  static const _dettagliNotifica = NotificationDetails(
    android: AndroidNotificationDetails(
      _canaleId,
      _canaleNome,
      channelDescription: _canaleDescrizione,
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  Future<void> inizializza() async {
    if (_inizializzato || !_supportato) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Europe/Rome'));

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: settings);
      _inizializzato = true;
    } catch (e) {
      debugPrint('Inizializzazione notifiche non riuscita: $e');
    }
  }

  /// Chiede il permesso di inviare notifiche (Android 13+).
  /// Restituisce true se il permesso è concesso o non necessario.
  Future<bool> richiediPermesso() async {
    if (!_supportato) return true;
    await inizializza();
    try {
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android == null) return true;
      final concesso = await android.requestNotificationsPermission();
      return concesso ?? true;
    } catch (e) {
      debugPrint('Richiesta permesso notifiche non riuscita: $e');
      return false;
    }
  }

  /// Aggiorna le notifiche per una singola nota (annulla quelle precedenti e,
  /// se la nota ha notifiche attive e non è completata, le ripianifica).
  Future<void> aggiornaPerNota(Nota nota) async {
    if (!_supportato) return;
    await inizializza();
    await annullaPerNota(nota.progressivo);
    if (!nota.notifica.attiva || nota.fatta || nota.notifica.giorni.isEmpty) {
      return;
    }
    await _pianificaNota(nota);
  }

  /// Annulla tutte le notifiche associate alla nota con [progressivo].
  Future<void> annullaPerNota(int progressivo) async {
    if (!_supportato) return;
    await inizializza();
    try {
      for (var slot = 1; slot <= 7; slot++) {
        await _plugin.cancel(id: _idNotifica(progressivo, slot));
      }
      for (var i = 0; i < _maxFestiviPerNota; i++) {
        await _plugin.cancel(id: _idNotifica(progressivo, 10 + i));
      }
    } catch (e) {
      debugPrint('Annullamento notifiche nota $progressivo non riuscito: $e');
    }
  }

  /// Cancella e ripianifica tutte le notifiche attive (chiamata all'avvio
  /// dell'app e dopo il ripristino di un backup per tenere aggiornate le
  /// festività future).
  Future<void> risincronizzaTutte(List<Nota> note) async {
    if (!_supportato) return;
    await inizializza();
    try {
      await _plugin.cancelAllPendingNotifications();
      for (final nota in note) {
        if (nota.notifica.attiva &&
            !nota.fatta &&
            nota.notifica.giorni.isNotEmpty) {
          await _pianificaNota(nota);
        }
      }
    } catch (e) {
      debugPrint('Risincronizzazione notifiche non riuscita: $e');
    }
  }

  Future<void> _pianificaNota(Nota nota) async {
    final config = nota.notifica;
    final titolo = 'Da fare · Nota n. ${nota.progressivo}';
    final corpo = nota.testo;
    final ora = config.ora;
    final minuto = config.minuto;
    final adesso = tz.TZDateTime.now(tz.local);

    // 1. Notifiche settimanali per ogni giorno selezionato.
    for (final giorno in config.giorni) {
      final primaData = _prossimaOccorrenzaSettimanale(
        adesso: adesso,
        giornoIso: giorno,
        ora: ora,
        minuto: minuto,
      );
      try {
        await _plugin.zonedSchedule(
          id: _idNotifica(nota.progressivo, giorno),
          title: titolo,
          body: corpo,
          scheduledDate: primaData,
          notificationDetails: _dettagliNotifica,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      } catch (e) {
        debugPrint(
          'Pianificazione notifica settimanale nota ${nota.progressivo} '
          'giorno $giorno non riuscita: $e',
        );
      }
    }

    // 2. Festività nazionali italiane (una tantum nei prossimi 365 giorni),
    //    escludendo i giorni già coperti dalle notifiche settimanali.
    if (config.includiFestivi) {
      final fine = adesso.add(const Duration(days: _orizzonteFestiviGiorni));
      final festivi = FestivitaItaliane.prossime(
        da: DateTime(adesso.year, adesso.month, adesso.day),
        a: DateTime(fine.year, fine.month, fine.day),
        giorniGiaCoperti: config.giorni,
      );

      var slot = 0;
      for (final d in festivi) {
        if (slot >= _maxFestiviPerNota) break;
        final dataNotifica = tz.TZDateTime(
          tz.local,
          d.year,
          d.month,
          d.day,
          ora,
          minuto,
        );
        if (!dataNotifica.isAfter(adesso)) continue;
        try {
          await _plugin.zonedSchedule(
            id: _idNotifica(nota.progressivo, 10 + slot),
            title: titolo,
            body: corpo,
            scheduledDate: dataNotifica,
            notificationDetails: _dettagliNotifica,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
          slot++;
        } catch (e) {
          debugPrint(
            'Pianificazione notifica festivo nota ${nota.progressivo} '
            'data $d non riuscita: $e',
          );
        }
      }
    }
  }

  tz.TZDateTime _prossimaOccorrenzaSettimanale({
    required tz.TZDateTime adesso,
    required int giornoIso,
    required int ora,
    required int minuto,
  }) {
    var candidata = tz.TZDateTime(
      tz.local,
      adesso.year,
      adesso.month,
      adesso.day,
      ora,
      minuto,
    );
    var delta = (giornoIso - candidata.weekday) % 7;
    if (delta == 0 && !candidata.isAfter(adesso)) {
      delta = 7;
    }
    if (delta > 0) {
      candidata = candidata.add(Duration(days: delta));
    }
    return candidata;
  }

  int _idNotifica(int progressivo, int slot) =>
      (progressivo.abs() % 10000000) * 100 + slot;
}
