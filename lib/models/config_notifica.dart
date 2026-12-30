import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Scorciatoie rapide per selezionare i giorni di invio della notifica.
enum ScorciatoiaGiorni {
  tuttiIGiorni('Tutti i giorni'),
  feriali('Giorni feriali'),
  weekend('Weekend'),
  weekendEFestivi('Weekend + festivi'),
  personalizzato('Personalizzato');

  final String etichetta;
  const ScorciatoiaGiorni(this.etichetta);
}

/// Configurazione della notifica associata a una nota.
class ConfigNotifica {
  static const int oraDefault = 9;
  static const int minutoDefault = 0;
  static const Set<int> giorniTutti = {1, 2, 3, 4, 5, 6, 7};
  static const Set<int> giorniFeriali = {1, 2, 3, 4, 5};
  static const Set<int> giorniWeekend = {6, 7};

  final bool attiva;
  final int ora; // 0..23
  final int minuto; // 0..59

  /// Giorni ISO della settimana (1 = Lunedì ... 7 = Domenica).
  final Set<int> giorni;

  /// Se true, la notifica viene inviata anche nei giorni festivi nazionali
  /// italiani (fissi + Pasqua/Pasquetta).
  final bool includiFestivi;

  const ConfigNotifica({
    this.attiva = false,
    this.ora = oraDefault,
    this.minuto = minutoDefault,
    this.giorni = giorniWeekend,
    this.includiFestivi = false,
  });

  /// Configurazione preimpostata quando l'utente abilita la notifica.
  factory ConfigNotifica.predefinitaAttiva() => const ConfigNotifica(
    attiva: true,
    ora: oraDefault,
    minuto: minutoDefault,
    giorni: giorniWeekend,
    includiFestivi: false,
  );

  TimeOfDay get timeOfDay => TimeOfDay(hour: ora, minute: minuto);

  String get orarioFormattato =>
      '${ora.toString().padLeft(2, '0')}:${minuto.toString().padLeft(2, '0')}';

  /// Scorciatoia corrispondente alla selezione attuale.
  ScorciatoiaGiorni get scorciatoia {
    if (includiFestivi && setEquals(giorni, giorniWeekend)) {
      return ScorciatoiaGiorni.weekendEFestivi;
    }
    if (!includiFestivi) {
      if (setEquals(giorni, giorniTutti)) return ScorciatoiaGiorni.tuttiIGiorni;
      if (setEquals(giorni, giorniFeriali)) return ScorciatoiaGiorni.feriali;
      if (setEquals(giorni, giorniWeekend)) return ScorciatoiaGiorni.weekend;
    }
    return ScorciatoiaGiorni.personalizzato;
  }

  /// Breve descrizione leggibile della notifica (es. per badge/tooltip).
  String get riepilogo {
    final descGiorni = switch (scorciatoia) {
      ScorciatoiaGiorni.tuttiIGiorni => 'Tutti i giorni',
      ScorciatoiaGiorni.feriali => 'Lun–Ven',
      ScorciatoiaGiorni.weekend => 'Weekend',
      ScorciatoiaGiorni.weekendEFestivi => 'Weekend + festivi',
      ScorciatoiaGiorni.personalizzato => _giorniBrevi(),
    };
    return '$orarioFormattato · $descGiorni';
  }

  String _giorniBrevi() {
    const nomi = {
      1: 'Lun',
      2: 'Mar',
      3: 'Mer',
      4: 'Gio',
      5: 'Ven',
      6: 'Sab',
      7: 'Dom',
    };
    final ordinati = giorni.toList()..sort();
    return ordinati.map((g) => nomi[g]).whereType<String>().join(', ');
  }

  ConfigNotifica copyWith({
    bool? attiva,
    int? ora,
    int? minuto,
    Set<int>? giorni,
    bool? includiFestivi,
  }) => ConfigNotifica(
    attiva: attiva ?? this.attiva,
    ora: ora ?? this.ora,
    minuto: minuto ?? this.minuto,
    giorni: giorni ?? Set<int>.from(this.giorni),
    includiFestivi: includiFestivi ?? this.includiFestivi,
  );

  Map<String, dynamic> toJson() => {
    'attiva': attiva,
    'ora': ora,
    'minuto': minuto,
    'giorni': giorni.toList()..sort(),
    'includiFestivi': includiFestivi,
  };

  factory ConfigNotifica.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const ConfigNotifica();
    final rawGiorni = json['giorni'];
    final Set<int> giorni = rawGiorni is List
        ? rawGiorni.whereType<int>().where((g) => g >= 1 && g <= 7).toSet()
        : {...giorniWeekend};
    return ConfigNotifica(
      attiva: json['attiva'] as bool? ?? false,
      ora: (json['ora'] as int? ?? oraDefault).clamp(0, 23),
      minuto: (json['minuto'] as int? ?? minutoDefault).clamp(0, 59),
      giorni: giorni,
      includiFestivi: json['includiFestivi'] as bool? ?? false,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ConfigNotifica &&
          attiva == other.attiva &&
          ora == other.ora &&
          minuto == other.minuto &&
          includiFestivi == other.includiFestivi &&
          setEquals(giorni, other.giorni);

  @override
  int get hashCode => Object.hash(
    attiva,
    ora,
    minuto,
    includiFestivi,
    Object.hashAll(giorni.toList()..sort()),
  );
}
