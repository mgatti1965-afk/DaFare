/// Calcola le festività nazionali italiane (fisse + Pasqua e Pasquetta).
class FestivitaItaliane {
  const FestivitaItaliane._();

  /// Restituisce la data della Pasqua gregoriana per l'[anno] indicato
  /// (algoritmo di Meeus/Jones/Butcher).
  static DateTime pasqua(int anno) {
    final a = anno % 19;
    final b = anno ~/ 100;
    final c = anno % 100;
    final d = b ~/ 4;
    final e = b % 4;
    final f = (b + 8) ~/ 25;
    final g = (b - f + 1) ~/ 3;
    final h = (19 * a + b - d - g + 15) % 30;
    final i = c ~/ 4;
    final k = c % 4;
    final l = (32 + 2 * e + 2 * i - h - k) % 7;
    final m = (a + 11 * h + 22 * l) ~/ 451;
    final mese = (h + l - 7 * m + 114) ~/ 31;
    final giorno = ((h + l - 7 * m + 114) % 31) + 1;
    return DateTime(anno, mese, giorno);
  }

  /// Elenco ordinato di tutte le festività nazionali italiane dell'[anno].
  static List<DateTime> perAnno(int anno) {
    final p = pasqua(anno);
    final pasquetta = DateTime(p.year, p.month, p.day + 1);
    final festivi = <DateTime>[
      DateTime(anno, 1, 1), // Capodanno
      DateTime(anno, 1, 6), // Epifania
      p, // Pasqua
      pasquetta, // Lunedì dell'Angelo (Pasquetta)
      DateTime(anno, 4, 25), // Festa della Liberazione
      DateTime(anno, 5, 1), // Festa dei Lavoratori
      DateTime(anno, 6, 2), // Festa della Repubblica
      DateTime(anno, 8, 15), // Ferragosto
      DateTime(anno, 11, 1), // Ognissanti
      DateTime(anno, 12, 8), // Immacolata Concezione
      DateTime(anno, 12, 25), // Natale
      DateTime(anno, 12, 26), // Santo Stefano
    ];
    festivi.sort();
    return festivi;
  }

  /// Restituisce tutte le festività comprese tra [da] (inclusa) e [a] (inclusa),
  /// opzionalmente escludendo i giorni della settimana già coperti da
  /// [giorniGiaCoperti] (numeri ISO 1..7) per evitare notifiche doppie.
  static List<DateTime> prossime({
    required DateTime da,
    required DateTime a,
    Set<int> giorniGiaCoperti = const {},
  }) {
    final inizio = DateTime(da.year, da.month, da.day);
    final fine = DateTime(a.year, a.month, a.day);
    final risultato = <DateTime>[];
    for (var anno = inizio.year; anno <= fine.year; anno++) {
      for (final d in perAnno(anno)) {
        if (d.isBefore(inizio) || d.isAfter(fine)) continue;
        if (giorniGiaCoperti.contains(d.weekday)) continue;
        risultato.add(d);
      }
    }
    return risultato;
  }
}
