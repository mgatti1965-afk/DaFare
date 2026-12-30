import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/categoria.dart';
import '../models/filtro_stato.dart';
import '../models/nota.dart';

/// Salva le note sul dispositivo (SharedPreferences, in formato JSON).
class NoteRepository {
  static const _chiaveNote = 'note';
  static const _chiaveUltimoProgressivo = 'ultimo_progressivo';
  static const _chiaveOrdineCrescente = 'ordine_crescente';
  static const _chiaveFiltroStato = 'filtro_stato';
  static const _chiaveCategorie = 'categorie';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Nota>> carica() async {
    final raw = (await _prefs).getString(_chiaveNote);
    if (raw == null) return [];
    final lista = jsonDecode(raw) as List<dynamic>;
    return lista.map((e) => Nota.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<void> salva(List<Nota> note) async {
    final raw = jsonEncode(note.map((n) => n.toJson()).toList());
    await (await _prefs).setString(_chiaveNote, raw);
  }

  /// Il progressivo che verrà assegnato alla prossima nota (non lo consuma).
  Future<int> prossimoProgressivo() async {
    final ultimo = (await _prefs).getInt(_chiaveUltimoProgressivo) ?? 0;
    return ultimo + 1;
  }

  /// Registra che [progressivo] è stato usato, così non verrà riassegnato.
  Future<void> consumaProgressivo(int progressivo) async {
    final prefs = await _prefs;
    final ultimo = prefs.getInt(_chiaveUltimoProgressivo) ?? 0;
    if (progressivo > ultimo) {
      await prefs.setInt(_chiaveUltimoProgressivo, progressivo);
    }
  }

  Future<bool> caricaOrdineCrescente() async =>
      (await _prefs).getBool(_chiaveOrdineCrescente) ?? true;

  Future<void> salvaOrdineCrescente(bool crescente) async =>
      (await _prefs).setBool(_chiaveOrdineCrescente, crescente);

  /// Le categorie salvate; al primo avvio quelle predefinite.
  Future<List<Categoria>> caricaCategorie() async {
    final raw = (await _prefs).getString(_chiaveCategorie);
    if (raw == null) return [...Categoria.predefinite];
    return (jsonDecode(raw) as List<dynamic>)
        .map((e) => Categoria.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> salvaCategorie(List<Categoria> categorie) async {
    final raw = jsonEncode(categorie.map((c) => c.toJson()).toList());
    await (await _prefs).setString(_chiaveCategorie, raw);
  }

  Future<FiltroStato> caricaFiltroStato() async =>
      FiltroStato.daNome((await _prefs).getString(_chiaveFiltroStato));

  Future<void> salvaFiltroStato(FiltroStato filtro) async =>
      (await _prefs).setString(_chiaveFiltroStato, filtro.name);

  /// Esporta tutti i dati (note, categorie e impostazioni) in un unico JSON.
  Future<String> esportaBackupJson() async {
    final prefs = await _prefs;
    final note = await carica();
    final categorie = await caricaCategorie();
    final ultimoProgressivo = prefs.getInt(_chiaveUltimoProgressivo) ?? 0;
    final ordineCrescente = await caricaOrdineCrescente();
    final filtroStato = await caricaFiltroStato();

    final dati = <String, dynamic>{
      'versione': 1,
      'esportatoIl': DateTime.now().toIso8601String(),
      'ultimoProgressivo': ultimoProgressivo,
      'ordineCrescente': ordineCrescente,
      'filtroStato': filtroStato.name,
      'categorie': categorie.map((c) => c.toJson()).toList(),
      'note': note.map((n) => n.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(dati);
  }

  /// Sostituisce completamente i dati attuali con quelli del backup JSON.
  /// Lancia [FormatException] se il file non è un backup valido.
  Future<({int note, int categorie})> importaBackupJson(String raw) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Formato backup non valido.');
    }
    final rawNote = decoded['note'];
    final rawCategorie = decoded['categorie'];
    if (rawNote is! List || rawCategorie is! List) {
      throw const FormatException(
        'Il file non contiene elenchi di note e categorie validi.',
      );
    }

    final note = rawNote
        .map((e) => Nota.fromJson(e as Map<String, dynamic>))
        .toList();
    final categorie = rawCategorie
        .map((e) => Categoria.fromJson(e as Map<String, dynamic>))
        .toList();

    var ultimoProgressivo = decoded['ultimoProgressivo'] is int
        ? decoded['ultimoProgressivo'] as int
        : 0;
    for (final n in note) {
      if (n.progressivo > ultimoProgressivo) {
        ultimoProgressivo = n.progressivo;
      }
    }

    final ordineCrescente = decoded['ordineCrescente'] is bool
        ? decoded['ordineCrescente'] as bool
        : true;
    final filtroStato = FiltroStato.daNome(decoded['filtroStato'] as String?);

    final prefs = await _prefs;
    await prefs.setString(
      _chiaveNote,
      jsonEncode(note.map((n) => n.toJson()).toList()),
    );
    await prefs.setString(
      _chiaveCategorie,
      jsonEncode(categorie.map((c) => c.toJson()).toList()),
    );
    await prefs.setInt(_chiaveUltimoProgressivo, ultimoProgressivo);
    await prefs.setBool(_chiaveOrdineCrescente, ordineCrescente);
    await prefs.setString(_chiaveFiltroStato, filtroStato.name);

    return (note: note.length, categorie: categorie.length);
  }
}
