import 'package:flutter/material.dart';

import '../models/categoria.dart';
import 'note_repository.dart';

/// Tiene l'elenco delle categorie, lo salva a ogni modifica e avvisa le
/// schermate interessate (è un [ChangeNotifier]).
class CategorieController extends ChangeNotifier {
  final NoteRepository _repo;

  CategorieController(this._repo);

  List<Categoria> _categorie = [];

  List<Categoria> get categorie => List.unmodifiable(_categorie);

  Future<void> carica() async {
    _categorie = await _repo.caricaCategorie();
    notifyListeners();
  }

  /// La categoria con questo id, o null se non esiste (o è stata eliminata).
  Categoria? perId(String? id) {
    if (id == null) return null;
    for (final c in _categorie) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// La categoria da mostrare per una nota: la sua, oppure "Non assegnata"
  /// se non ne ha (o se la sua è stata eliminata).
  Categoria perNota(String? categoriaId) =>
      perId(categoriaId) ?? Categoria.nonAssegnata;

  /// true se esiste già una categoria con questo nome (maiuscole ignorate),
  /// compreso il nome riservato "Non assegnata".
  bool nomeEsiste(String nome, {String? esclusoId}) {
    final n = nome.trim().toLowerCase();
    return n == Categoria.nonAssegnata.nome.toLowerCase() ||
        _categorie.any((c) => c.id != esclusoId && c.nome.toLowerCase() == n);
  }

  Future<Categoria> aggiungi({
    required String nome,
    required Color colore,
    required String icona,
  }) async {
    final nuova = Categoria(
      id: 'c${DateTime.now().microsecondsSinceEpoch}',
      nome: nome.trim(),
      colore: colore,
      icona: icona,
    );
    _categorie.add(nuova);
    await _salva();
    return nuova;
  }

  Future<void> aggiorna(Categoria categoria) async {
    final i = _categorie.indexWhere((c) => c.id == categoria.id);
    if (i < 0) return;
    _categorie[i] = categoria;
    await _salva();
  }

  Future<void> elimina(String id) async {
    _categorie.removeWhere((c) => c.id == id);
    await _salva();
  }

  /// Sposta una categoria (indici come in [ReorderableListView.onReorderItem],
  /// cioè [aIndice] è già la posizione finale).
  Future<void> riordina(int daIndice, int aIndice) async {
    final c = _categorie.removeAt(daIndice);
    _categorie.insert(aIndice, c);
    await _salva();
  }

  Future<void> _salva() async {
    notifyListeners();
    await _repo.salvaCategorie(_categorie);
  }
}
