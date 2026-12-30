import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/categorie_controller.dart';
import '../data/notifiche_service.dart';
import '../models/categoria.dart';
import '../models/config_notifica.dart';
import '../models/nota.dart';
import '../widgets/categoria_dialog.dart';
import '../widgets/notifica_panel.dart';

/// Esito della schermata: la nota salvata, oppure la richiesta di eliminarla.
typedef EsitoModifica = ({Nota? salvata, bool eliminata});

/// Schermata per creare una nuova nota o modificarne una esistente.
class NotaEditScreen extends StatefulWidget {
  /// Nota da modificare; null se se ne crea una nuova.
  final Nota? nota;

  /// Progressivo proposto per una nuova nota (ignorato in modifica).
  final int progressivoProposto;

  /// Categoria proposta per una nuova nota (ignorata in modifica).
  final String? categoriaIniziale;

  final CategorieController categorie;

  const NotaEditScreen({
    super.key,
    this.nota,
    required this.progressivoProposto,
    this.categoriaIniziale,
    required this.categorie,
  });

  @override
  State<NotaEditScreen> createState() => _NotaEditScreenState();
}

class _NotaEditScreenState extends State<NotaEditScreen> {
  static final _formatoData = DateFormat('EEEE d MMMM yyyy', 'it_IT');
  static final _formatoOra = DateFormat('HH:mm', 'it_IT');

  late final TextEditingController _testo;
  late DateTime _dataOra;
  late bool _fatta;
  late ConfigNotifica _notifica;
  String? _categoriaId;
  String? _categoriaIniziale;

  bool get _nuova => widget.nota == null;
  int get _progressivo =>
      widget.nota?.progressivo ?? widget.progressivoProposto;

  bool get _modificata =>
      _testo.text.trim() != (widget.nota?.testo ?? '') ||
      _categoriaId != _categoriaIniziale ||
      _fatta != (widget.nota?.fatta ?? false) ||
      _notifica != (widget.nota?.notifica ?? const ConfigNotifica()) ||
      (!_nuova && _dataOra != widget.nota!.dataOra);

  @override
  void initState() {
    super.initState();
    _testo = TextEditingController(text: widget.nota?.testo ?? '');
    _dataOra = widget.nota?.dataOra ?? DateTime.now();
    _fatta = widget.nota?.fatta ?? false;
    _notifica = widget.nota?.notifica ?? const ConfigNotifica();
    // Se la categoria della nota (o quella proposta) è stata eliminata, non ne ha più.
    final idPartenza = _nuova ? widget.categoriaIniziale : widget.nota?.categoriaId;
    _categoriaIniziale = widget.categorie.perId(idPartenza)?.id;
    _categoriaId = _categoriaIniziale;
  }

  @override
  void dispose() {
    _testo.dispose();
    super.dispose();
  }

  // ---------- Data e ora ----------

  Future<void> _scegliDataOra() async {
    final data = await showDatePicker(
      context: context,
      initialDate: _dataOra,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (data == null || !mounted) return;
    final ora = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_dataOra),
    );
    if (ora == null) return;
    setState(() {
      _dataOra = DateTime(
        data.year,
        data.month,
        data.day,
        ora.hour,
        ora.minute,
      );
    });
  }

  // ---------- Salva / elimina / esci ----------

  Future<void> _salva() async {
    final testo = _testo.text.trim();
    if (testo.isEmpty) {
      _mostraMessaggio('Scrivi o detta qualcosa prima di salvare.');
      return;
    }
    if (_notifica.attiva && _notifica.giorni.isEmpty) {
      _mostraMessaggio('Seleziona almeno un giorno');
      return;
    }
    if (_nuova && _categoriaId == null) {
      final conferma = await _chiediConferma(
        titolo: 'Salvare senza categoria?',
        messaggio: 'Non hai scelto nessuna categoria per questa nota.',
        azione: 'Salva',
      );
      if (!conferma || !mounted) return;
    }
    final nota = Nota(
      progressivo: _progressivo,
      testo: testo,
      dataOra: _dataOra,
      fatta: _fatta,
      categoriaId: _categoriaId,
      notifica: _notifica,
    );
    Navigator.of(context).pop<EsitoModifica>((salvata: nota, eliminata: false));
  }

  Future<void> _elimina() async {
    final conferma = await _chiediConferma(
      titolo: 'Eliminare la nota n. $_progressivo?',
      messaggio: 'L\'operazione non si può annullare.',
      azione: 'Elimina',
    );
    if (conferma && mounted) {
      Navigator.of(context)
          .pop<EsitoModifica>((salvata: null, eliminata: true));
    }
  }

  Future<void> _gestisciUscita(bool uscitaAvvenuta, Object? _) async {
    if (uscitaAvvenuta) return;
    final esci = await _chiediConferma(
      titolo: 'Uscire senza salvare?',
      messaggio: 'Le modifiche andranno perse.',
      azione: 'Esci',
    );
    if (esci && mounted) Navigator.of(context).pop();
  }

  Future<bool> _chiediConferma({
    required String titolo,
    required String messaggio,
    required String azione,
  }) async {
    final risposta = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titolo),
        content: Text(messaggio),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(azione),
          ),
        ],
      ),
    );
    return risposta ?? false;
  }

  void _mostraMessaggio(String testo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(testo)));
  }

  // ---------- UI ----------

  /// Id del chip selezionato (anche per "Non assegnata").
  String get _scelta => _categoriaId ?? Categoria.nonAssegnata.id;

  Future<void> _nuovaCategoria() async {
    final creata = await mostraDialogCategoria(context, widget.categorie);
    if (creata != null) setState(() => _categoriaId = creata.id);
  }

  Widget _selettoreCategoria() {
    return ListenableBuilder(
      listenable: widget.categorie,
      builder: (context, _) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final c in [
            ...widget.categorie.categorie,
            Categoria.nonAssegnata,
          ])
            ChoiceChip(
              avatar: Icon(
                c.iconData,
                color: _scelta == c.id ? c.coloreTesto : c.colore,
              ),
              label: Text(c.nome),
              selected: _scelta == c.id,
              selectedColor: c.colore,
              showCheckmark: false,
              labelStyle: _scelta == c.id
                  ? TextStyle(color: c.coloreTesto)
                  : null,
              side: BorderSide(color: c.colore),
              // "Non assegnata" si salva come nessuna categoria (null).
              onSelected: (_) =>
                  setState(() => _categoriaId = c.isNonAssegnata ? null : c.id),
            ),
          ActionChip(
            avatar: const Icon(Icons.add),
            label: const Text('Nuova'),
            onPressed: _nuovaCategoria,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_modificata,
      onPopInvokedWithResult: _gestisciUscita,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _nuova ? 'Nuova nota n. $_progressivo' : 'Nota n. $_progressivo',
          ),
          actions: [
            if (!_nuova)
              IconButton(
                tooltip: 'Elimina',
                icon: const Icon(Icons.delete_outline),
                onPressed: _elimina,
              ),
            IconButton(
              tooltip: 'Salva',
              icon: const Icon(Icons.check),
              onPressed: _salva,
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              margin: EdgeInsets.zero,
              child: ListTile(
                leading: const Icon(Icons.event),
                title: Text(_formatoData.format(_dataOra)),
                subtitle: Text('ore ${_formatoOra.format(_dataOra)}'),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: _scegliDataOra,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _testo,
              autofocus: _nuova,
              minLines: 5,
              maxLines: null,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Cosa devo fare?',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
                helperText: 'Scrivi oppure usa il microfono della tastiera',
              ),
            ),
            const SizedBox(height: 24),
            Text('Categoria', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            _selettoreCategoria(),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Fatta'),
              subtitle: const Text('Segna questa cosa come completata'),
              value: _fatta,
              onChanged: (v) => setState(() => _fatta = v),
            ),
            const SizedBox(height: 12),
            NotificaPanel(
              value: _notifica,
              onChanged: (nuova) => setState(() => _notifica = nuova),
              onAttivata: () async {
                final permesso =
                    await NotificheService.instance.richiediPermesso();
                if (!permesso && mounted) {
                  _mostraMessaggio(
                    'Permesso notifiche negato: abilitalo nelle impostazioni.',
                  );
                }
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
