import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/categorie_controller.dart';
import '../data/note_repository.dart';
import '../data/notifiche_service.dart';
import '../models/categoria.dart';
import '../models/filtro_stato.dart';
import '../models/nota.dart';
import 'categorie_screen.dart';
import 'nota_edit_screen.dart';

/// Elenco delle note, con ricerca, filtri (stato e categoria) e ordinamento
/// per progressivo crescente o decrescente.
class NoteListScreen extends StatefulWidget {
  final NoteRepository repository;
  final CategorieController categorie;

  const NoteListScreen({
    super.key,
    required this.repository,
    required this.categorie,
  });

  @override
  State<NoteListScreen> createState() => _NoteListScreenState();
}

class _NoteListScreenState extends State<NoteListScreen> {
  static final _formatoDataOra = DateFormat('EEE d MMM yyyy, HH:mm', 'it_IT');

  NoteRepository get _repo => widget.repository;

  List<Nota> _note = [];
  bool _caricamento = true;

  // Ordinamento e filtri
  bool _crescente = true;
  FiltroStato _filtroStato = FiltroStato.daFare;
  String? _filtroCategoria; // id della categoria, null = tutte

  // Ricerca
  bool _inRicerca = false;
  final _campoRicerca = TextEditingController();
  String get _ricerca => _campoRicerca.text;

  CategorieController get _categorie => widget.categorie;

  bool _visibile(Nota n) {
    final categoria = _categorie.perNota(n.categoriaId);
    return _filtroStato.include(n) &&
        (_filtroCategoria == null || categoria.id == _filtroCategoria) &&
        n.corrisponde(_ricerca, nomeCategoria: categoria.nome);
  }

  List<Nota> get _noteVisibili {
    final lista = _note.where(_visibile).toList();
    lista.sort(
      (a, b) => _crescente
          ? a.progressivo.compareTo(b.progressivo)
          : b.progressivo.compareTo(a.progressivo),
    );
    return lista;
  }

  @override
  void initState() {
    super.initState();
    _categorie.addListener(_categorieCambiate);
    _carica();
  }

  @override
  void dispose() {
    _categorie.removeListener(_categorieCambiate);
    _campoRicerca.dispose();
    super.dispose();
  }

  Future<void> _carica() async {
    await _categorie.carica();
    final note = await _repo.carica();
    final crescente = await _repo.caricaOrdineCrescente();
    final filtro = await _repo.caricaFiltroStato();
    if (!mounted) return;
    setState(() {
      _note = note;
      _crescente = crescente;
      _filtroStato = filtro;
      _caricamento = false;
    });
    await NotificheService.instance.risincronizzaTutte(note);
  }

  // ---------- Ordinamento, filtri, ricerca ----------

  Future<void> _invertiOrdine() async {
    setState(() => _crescente = !_crescente);
    await _repo.salvaOrdineCrescente(_crescente);
  }

  Future<void> _cambiaFiltroStato(FiltroStato filtro) async {
    setState(() => _filtroStato = filtro);
    await _repo.salvaFiltroStato(filtro);
  }

  void _apriRicerca() => setState(() => _inRicerca = true);

  void _chiudiRicerca() {
    _campoRicerca.clear();
    setState(() => _inRicerca = false);
  }

  // ---------- Categorie ----------

  /// Chiamata quando le categorie cambiano (aggiunte, modificate, eliminate,
  /// riordinate): ridisegna e toglie dalle note le categorie eliminate.
  void _categorieCambiate() {
    if (!mounted) return;
    final orfane = _note
        .where(
          (n) =>
              n.categoriaId != null && _categorie.perId(n.categoriaId) == null,
        )
        .map((n) => n.progressivo)
        .toSet();
    setState(() {
      if (_filtroCategoria != Categoria.nonAssegnata.id &&
          _categorie.perId(_filtroCategoria) == null) {
        _filtroCategoria = null;
      }
      if (orfane.isNotEmpty) {
        _note = [
          for (final n in _note)
            orfane.contains(n.progressivo)
                ? n.copyWith(categoriaId: () => null)
                : n,
        ];
      }
    });
    if (orfane.isNotEmpty) _repo.salva(_note);
  }

  void _gestisciCategorie() {
    final conteggi = <String, int>{};
    for (final n in _note) {
      final id = _categorie.perNota(n.categoriaId).id;
      conteggi[id] = (conteggi[id] ?? 0) + 1;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            CategorieScreen(categorie: _categorie, notePerCategoria: conteggi),
      ),
    );
  }

  // ---------- Operazioni sulle note ----------

  Future<void> _nuovaNota() async {
    final progressivo = await _repo.prossimoProgressivo();
    if (!mounted) return;
    final esito = await Navigator.of(context).push<EsitoModifica>(
      MaterialPageRoute(
        builder: (_) => NotaEditScreen(
          progressivoProposto: progressivo,
          categoriaIniziale: _filtroCategoria,
          categorie: _categorie,
        ),
      ),
    );
    final nota = esito?.salvata;
    if (nota == null) return;
    await _repo.consumaProgressivo(nota.progressivo);
    setState(() => _note.add(nota));
    await _repo.salva(_note);
    await NotificheService.instance.aggiornaPerNota(nota);
    _avvisaSeNascosta(nota);
  }

  Future<void> _apriNota(Nota nota) async {
    final esito = await Navigator.of(context).push<EsitoModifica>(
      MaterialPageRoute(
        builder: (_) => NotaEditScreen(
          nota: nota,
          progressivoProposto: nota.progressivo,
          categorie: _categorie,
        ),
      ),
    );
    if (esito == null) return;
    if (esito.eliminata) {
      await _elimina(nota, conAnnulla: false);
    } else if (esito.salvata != null) {
      await _sostituisci(esito.salvata!);
      _avvisaSeNascosta(esito.salvata!);
    }
  }

  Future<void> _sostituisci(Nota nota) async {
    setState(() {
      final i = _note.indexWhere((n) => n.progressivo == nota.progressivo);
      if (i >= 0) _note[i] = nota;
    });
    await _repo.salva(_note);
    await NotificheService.instance.aggiornaPerNota(nota);
  }

  Future<void> _impostaFatta(Nota nota, bool fatta) async {
    final aggiornata = nota.copyWith(fatta: fatta);
    await _sostituisci(aggiornata);
    if (!mounted || _visibile(aggiornata)) return;
    // Con il filtro attivo la nota sparisce dall'elenco: offri di annullare.
    _mostraMessaggio(
      fatta
          ? 'Nota n. ${nota.progressivo} segnata come fatta'
          : 'Nota n. ${nota.progressivo} riportata tra quelle da fare',
      annulla: () => _sostituisci(nota),
    );
  }

  Future<void> _confermaElimina(Nota nota) async {
    final conferma = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Eliminare la nota n. ${nota.progressivo}?'),
        content: const Text('Potrai annullare subito dopo dalla barra in basso.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );
    if (conferma == true && mounted) {
      await _elimina(nota);
    }
  }

  Future<void> _elimina(Nota nota, {bool conAnnulla = true}) async {
    setState(() => _note.removeWhere((n) => n.progressivo == nota.progressivo));
    await _repo.salva(_note);
    await NotificheService.instance.annullaPerNota(nota.progressivo);
    if (!mounted) return;
    _mostraMessaggio(
      'Nota n. ${nota.progressivo} eliminata',
      annulla: conAnnulla
          ? () async {
              setState(() => _note.add(nota));
              await _repo.salva(_note);
              await NotificheService.instance.aggiornaPerNota(nota);
            }
          : null,
    );
  }

  // ---------- Backup e ripristino ----------

  Future<void> _esportaBackup() async {
    try {
      final json = await _repo.esportaBackupJson();
      final bytes = utf8.encode(json);
      final timestamp = DateFormat('yyyy-MM-dd_HH-mm').format(DateTime.now());
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Salva backup',
        fileName: 'dafare_backup_$timestamp.json',
        mimeType: 'application/json',
        bytes: bytes,
      );
      if (uri == null || !mounted) return;
      _mostraMessaggio('Backup salvato.');
    } catch (e) {
      if (!mounted) return;
      _mostraMessaggio('Errore durante il salvataggio del backup.');
    }
  }

  Future<void> _ripristinaBackup() async {
    try {
      final files = await FilePicker.pickFiles(
        dialogTitle: 'Seleziona file di backup',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (files.isEmpty) return;

      final raw = utf8.decode(await files.single.readAsBytes());

      if (!mounted) return;
      final conferma = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Ripristinare il backup?'),
          content: const Text(
            'Tutti i dati attuali (note, categorie e impostazioni) '
            'verranno sostituiti dal backup selezionato.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annulla'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Ripristina'),
            ),
          ],
        ),
      );
      if (conferma != true) return;

      final esito = await _repo.importaBackupJson(raw);
      _filtroCategoria = null;
      await _carica();
      if (!mounted) return;
      _mostraMessaggio(
        'Backup ripristinato: ${esito.note} note, ${esito.categorie} categorie.',
      );
    } on FormatException {
      if (!mounted) return;
      _mostraMessaggio('File di backup non valido.');
    } catch (e) {
      if (!mounted) return;
      _mostraMessaggio('Errore durante il ripristino del backup.');
    }
  }

  void _avvisaSeNascosta(Nota nota) {
    if (!mounted || _visibile(nota)) return;
    _mostraMessaggio(
      'Nota n. ${nota.progressivo} salvata, ma nascosta dai filtri attivi',
    );
  }

  void _mostraMessaggio(String testo, {VoidCallback? annulla}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(testo),
          action: annulla != null
              ? SnackBarAction(label: 'Annulla', onPressed: annulla)
              : null,
        ),
      );
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    return PopScope(
      // Il tasto Indietro chiude prima la ricerca, poi l'app.
      canPop: !_inRicerca,
      onPopInvokedWithResult: (uscito, _) {
        if (!uscito) _chiudiRicerca();
      },
      child: Scaffold(
        appBar: _inRicerca ? _barraRicerca() : _barraNormale(),
        body: _caricamento
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  _filtri(),
                  Expanded(child: _elenco()),
                ],
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _nuovaNota,
          icon: const Icon(Icons.add),
          label: const Text('Nuova nota'),
        ),
      ),
    );
  }

  PreferredSizeWidget _barraNormale() => AppBar(
    title: const Text('Da fare'),
    actions: [
      IconButton(
        tooltip: 'Cerca',
        icon: const Icon(Icons.search),
        onPressed: _apriRicerca,
      ),
      IconButton(
        tooltip: 'Gestisci categorie',
        icon: const Icon(Icons.label_outline),
        onPressed: _gestisciCategorie,
      ),
      IconButton(
        tooltip: _crescente
            ? 'Ordine: progressivo crescente'
            : 'Ordine: progressivo decrescente',
        icon: Icon(_crescente ? Icons.arrow_upward : Icons.arrow_downward),
        onPressed: _invertiOrdine,
      ),
      PopupMenuButton<String>(
        tooltip: 'Altre opzioni',
        onSelected: (scelta) {
          if (scelta == 'esporta') {
            _esportaBackup();
          } else if (scelta == 'ripristina') {
            _ripristinaBackup();
          }
        },
        itemBuilder: (context) => const [
          PopupMenuItem(
            value: 'esporta',
            child: ListTile(
              leading: Icon(Icons.save_alt),
              title: Text('Esporta backup'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          PopupMenuItem(
            value: 'ripristina',
            child: ListTile(
              leading: Icon(Icons.restore),
              title: Text('Ripristina backup'),
              contentPadding: EdgeInsets.zero,
            ),
          ),
        ],
      ),
    ],
  );

  PreferredSizeWidget _barraRicerca() => AppBar(
    leading: IconButton(
      tooltip: 'Chiudi ricerca',
      icon: const Icon(Icons.arrow_back),
      onPressed: _chiudiRicerca,
    ),
    title: TextField(
      controller: _campoRicerca,
      autofocus: true,
      textInputAction: TextInputAction.search,
      decoration: const InputDecoration(
        hintText: 'Cerca nelle note…',
        border: InputBorder.none,
      ),
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      if (_ricerca.isNotEmpty)
        IconButton(
          tooltip: 'Cancella ricerca',
          icon: const Icon(Icons.clear),
          onPressed: () => setState(_campoRicerca.clear),
        ),
    ],
  );

  Widget _filtri() {
    int conta(FiltroStato f) => _note.where(f.include).length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<FiltroStato>(
            showSelectedIcon: false,
            segments: [
              for (final f in FiltroStato.values)
                ButtonSegment(
                  value: f,
                  label: Text('${f.etichetta} (${conta(f)})'),
                ),
            ],
            selected: {_filtroStato},
            onSelectionChanged: (s) => _cambiaFiltroStato(s.first),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in [
                  ..._categorie.categorie,
                  Categoria.nonAssegnata,
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: Icon(
                        c.iconData,
                        color: _filtroCategoria == c.id
                            ? c.coloreTesto
                            : c.colore,
                      ),
                      label: Text(c.nome),
                      selected: _filtroCategoria == c.id,
                      selectedColor: c.colore,
                      showCheckmark: false,
                      labelStyle: _filtroCategoria == c.id
                          ? TextStyle(color: c.coloreTesto)
                          : null,
                      side: BorderSide(color: c.colore),
                      // Toccare di nuovo la categoria scelta rimuove il filtro.
                      onSelected: (_) => setState(
                        () => _filtroCategoria = _filtroCategoria == c.id
                            ? null
                            : c.id,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _elenco() {
    final note = _noteVisibili;
    if (note.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            _note.isEmpty
                ? 'Nessuna nota.\nTocca "Nuova nota" per iniziare.'
                : 'Nessuna nota corrisponde a ricerca e filtri.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 88), // spazio per il FAB
      itemCount: note.length,
      itemBuilder: (context, i) => _riga(note[i]),
    );
  }

  Widget _riga(Nota nota) {
    final tema = Theme.of(context);
    final colori = tema.colorScheme;
    final categoria = _categorie.perId(nota.categoriaId);

    final stileTesto = nota.fatta
        ? TextStyle(
            decoration: TextDecoration.lineThrough,
            color: colori.onSurfaceVariant,
          )
        : null;

    final dettagli = [
      _formatoDataOra.format(nota.dataOra),
      if (categoria != null) categoria.nome,
    ].join(' · ');

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: categoria?.colore ?? Colors.transparent,
              width: 6,
            ),
          ),
        ),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor:
                categoria?.colore ?? colori.surfaceContainerHighest,
            foregroundColor: categoria?.coloreTesto ?? colori.onSurface,
            child: Text('${nota.progressivo}'),
          ),
          title: Text(
            nota.testo,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: stileTesto,
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(dettagli),
              if (nota.notifica.attiva) ...[
                const SizedBox(height: 2),
                Tooltip(
                  message: nota.fatta
                      ? 'Notifica sospesa (nota completata)'
                      : 'Notifica attiva: ${nota.notifica.riepilogo}',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        nota.fatta
                            ? Icons.notifications_paused_outlined
                            : Icons.notifications_active_outlined,
                        size: 14,
                        color: nota.fatta
                            ? colori.onSurfaceVariant
                            : colori.primary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          nota.notifica.riepilogo,
                          overflow: TextOverflow.ellipsis,
                          style: tema.textTheme.bodySmall?.copyWith(
                            color: nota.fatta
                                ? colori.onSurfaceVariant
                                : colori.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Checkbox(
                value: nota.fatta,
                onChanged: (v) => _impostaFatta(nota, v ?? false),
              ),
              IconButton(
                tooltip: 'Elimina nota n. ${nota.progressivo}',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _confermaElimina(nota),
              ),
            ],
          ),
          onTap: () => _apriNota(nota),
        ),
      ),
    );
  }
}
