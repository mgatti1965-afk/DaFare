import 'package:flutter/material.dart';

import '../models/config_notifica.dart';

/// Pannello intuitivo per configurare orario, scorciatoie rapide e giorni
/// della settimana per le notifiche di una nota.
class NotificaPanel extends StatelessWidget {
  final ConfigNotifica value;
  final ValueChanged<ConfigNotifica> onChanged;
  final VoidCallback? onAttivata;

  const NotificaPanel({
    super.key,
    required this.value,
    required this.onChanged,
    this.onAttivata,
  });

  static const _etichetteGiorni = [
    (1, 'L', 'Lunedì'),
    (2, 'M', 'Martedì'),
    (3, 'M', 'Mercoledì'),
    (4, 'G', 'Giovedì'),
    (5, 'V', 'Venerdì'),
    (6, 'S', 'Sabato'),
    (7, 'D', 'Domenica'),
  ];

  void _toggleAttiva(bool attiva) {
    if (attiva) {
      final nuova = value.giorni.isEmpty
          ? ConfigNotifica.predefinitaAttiva()
          : value.copyWith(attiva: true);
      onChanged(nuova);
      onAttivata?.call();
    } else {
      onChanged(value.copyWith(attiva: false));
    }
  }

  Future<void> _scegliOrario(BuildContext context) async {
    final scelta = await showTimePicker(
      context: context,
      initialTime: value.timeOfDay,
    );
    if (scelta == null) return;
    onChanged(value.copyWith(ora: scelta.hour, minuto: scelta.minute));
  }

  void _applicaScorciatoia(ScorciatoiaGiorni scorciatoia) {
    switch (scorciatoia) {
      case ScorciatoiaGiorni.tuttiIGiorni:
        onChanged(
          value.copyWith(
            giorni: {...ConfigNotifica.giorniTutti},
            includiFestivi: false,
          ),
        );
      case ScorciatoiaGiorni.feriali:
        onChanged(
          value.copyWith(
            giorni: {...ConfigNotifica.giorniFeriali},
            includiFestivi: false,
          ),
        );
      case ScorciatoiaGiorni.weekend:
        onChanged(
          value.copyWith(
            giorni: {...ConfigNotifica.giorniWeekend},
            includiFestivi: false,
          ),
        );
      case ScorciatoiaGiorni.weekendEFestivi:
        onChanged(
          value.copyWith(
            giorni: {...ConfigNotifica.giorniWeekend},
            includiFestivi: true,
          ),
        );
      case ScorciatoiaGiorni.personalizzato:
        // La modalità personalizzata si attiva cliccando le singole pillole.
        break;
    }
  }

  void _toggleGiorno(int giornoIso) {
    final nuovi = Set<int>.from(value.giorni);
    if (nuovi.contains(giornoIso)) {
      nuovi.remove(giornoIso);
    } else {
      nuovi.add(giornoIso);
    }
    onChanged(value.copyWith(giorni: nuovi));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final colori = tema.colorScheme;
    final scorciatoiaAttuale = value.scorciatoia;
    final nessunGiorno = value.attiva && value.giorni.isEmpty;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SwitchListTile(
              secondary: Icon(
                value.attiva
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: const Text('Notifica'),
              subtitle: Text(
                value.attiva ? value.riepilogo : 'Notifiche disabilitate',
              ),
              value: value.attiva,
              onChanged: _toggleAttiva,
            ),
            if (value.attiva) ...[
              const Divider(height: 1),
              // 1. Orario di invio (Time Picker)
              ListTile(
                leading: const Icon(Icons.schedule),
                title: const Text('Orario di invio'),
                trailing: FilledButton.tonalIcon(
                  onPressed: () => _scegliOrario(context),
                  icon: const Icon(Icons.access_time, size: 18),
                  label: Text(
                    value.orarioFormattato,
                    style: tema.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: colori.onSecondaryContainer,
                    ),
                  ),
                ),
                onTap: () => _scegliOrario(context),
              ),
              // 2. Scorciatoie rapide
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Frequenza', style: tema.textTheme.titleSmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final s in ScorciatoiaGiorni.values)
                          if (s != ScorciatoiaGiorni.personalizzato ||
                              scorciatoiaAttuale ==
                                  ScorciatoiaGiorni.personalizzato)
                            ChoiceChip(
                              label: Text(s.etichetta),
                              selected: scorciatoiaAttuale == s,
                              showCheckmark: false,
                              onSelected: (_) => _applicaScorciatoia(s),
                            ),
                      ],
                    ),
                    if (value.includiFestivi) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.event_available,
                            size: 16,
                            color: colori.primary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Inclusi festivi nazionali italiani',
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: colori.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              // 3. Pillole dei singoli giorni della settimana
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        for (final (iso, lettera, nome) in _etichetteGiorni)
                          _PillolaGiorno(
                            lettera: lettera,
                            tooltip: nome,
                            selezionato: value.giorni.contains(iso),
                            onTap: () => _toggleGiorno(iso),
                          ),
                      ],
                    ),
                    if (nessunGiorno) ...[
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            size: 16,
                            color: colori.error,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Seleziona almeno un giorno',
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: colori.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PillolaGiorno extends StatelessWidget {
  final String lettera;
  final String tooltip;
  final bool selezionato;
  final VoidCallback onTap;

  const _PillolaGiorno({
    required this.lettera,
    required this.tooltip,
    required this.selezionato,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colori = Theme.of(context).colorScheme;
    return Semantics(
      label: tooltip,
      selected: selezionato,
      button: true,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selezionato
                  ? colori.primary
                  : colori.surfaceContainerHighest,
              border: Border.all(
                color: selezionato ? colori.primary : colori.outlineVariant,
              ),
            ),
            child: Text(
              lettera,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selezionato ? colori.onPrimary : colori.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
