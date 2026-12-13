// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../daten.dart';
import '../erinnerung.dart';
import '../termin.dart';

/// Abschnitte der App auf der Einstellungsseite der Basis (Konto-Menue →
/// „Einstellungen“): Vorlauf fuer alle Termine (einzelne lassen sich beim
/// Termin ausschalten), Hinweis bei neuen Terminen, und alle kommenden
/// Termine auf einmal in den eigenen Kalender.
List<Widget> termineEinstellungen(TermineDaten daten) => [
      ErinnerungenAbschnitt(daten: daten),
      KalenderAbschnitt(daten: daten),
    ];

/// Wartet, bis die Einstellungen geladen sind, und baut dann neu, wenn sich
/// die Daten aendern.
class _MitEinstellungen extends StatefulWidget {
  const _MitEinstellungen({required this.daten, required this.bauen});
  final TermineDaten daten;
  final Widget Function(BuildContext context, TermineEinstellungen e) bauen;

  @override
  State<_MitEinstellungen> createState() => _MitEinstellungenState();
}

class _MitEinstellungenState extends State<_MitEinstellungen> {
  @override
  void initState() {
    super.initState();
    if (widget.daten.einstellungenJetzt == null) {
      widget.daten.einstellungen().then((_) {
        if (mounted) setState(() {});
      }, onError: (Object e) => Protokoll.schreiben('Einstellungen laden', e));
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.daten,
        builder: (context, _) {
          final e = widget.daten.einstellungenJetzt;
          return e == null ? const LadeAnzeige() : widget.bauen(context, e);
        },
      );
}

/// Wann die App erinnert.
class ErinnerungenAbschnitt extends StatelessWidget {
  const ErinnerungenAbschnitt({super.key, required this.daten});
  final TermineDaten daten;

  @override
  Widget build(BuildContext context) => _MitEinstellungen(
        daten: daten,
        bauen: (context, e) => EinstellungsAbschnitt(
          titel: 'Erinnerungen',
          symbol: Icons.notifications_outlined,
          erklaerung: 'Gilt für alle Termine; einzelne schaltest du beim Termin aus. Ganztägige: um 8 Uhr.',
          zeilen: [
            EinstellungsAuswahl<Vorlauf>(
              titel: 'Erinnerung vor Terminen',
              wert: e.vorlauf,
              optionen: {for (final v in Vorlauf.values) v: v.text},
              onChanged: (v) async {
                if (v.dauer != null) await Benachrichtigung.erlaubnisFragen();
                await daten.einstellungAendern((e) => e.vorlauf = v);
              },
            ),
            EinstellungsSchalter(
              titel: 'Bei neuen Terminen benachrichtigen',
              untertitel: RosenwegPlattform.istDesktop
                  ? 'Solange die App läuft, schaut sie alle 15 Minuten nach.'
                  : 'Die App schaut etwa alle 15 Minuten nach (mit Netz).',
              wert: e.neueMelden,
              onChanged: (v) => daten.einstellungAendern((e) => e.neueMelden = v),
            ),
          ],
        ),
      );
}

/// Alle kommenden Termine als eine Kalenderdatei.
class KalenderAbschnitt extends StatelessWidget {
  const KalenderAbschnitt({super.key, required this.daten});
  final TermineDaten daten;

  @override
  Widget build(BuildContext context) => _MitEinstellungen(
        daten: daten,
        bauen: (context, e) {
          final kommend = daten.gezeigt(DateTime.now()).where((t) => !t.vorbei(DateTime.now())).toList();
          return EinstellungsAbschnitt(
            titel: 'Alle kommenden Termine',
            symbol: Icons.calendar_month_outlined,
            erklaerung: kommend.isEmpty
                ? 'Zurzeit keine.'
                : '${kommend.length} Termine als eine Kalenderdatei – dein Kalender übernimmt sie auf einmal. '
                    'Nochmals übernehmen aktualisiert sie, statt sie zu verdoppeln.',
            zeilen: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(spacing: 12, runSpacing: 8, children: [
                    FilledButton.tonalIcon(
                      onPressed: kommend.isEmpty ? null : () => dateiOeffnen(context, _alle(kommend, e)),
                      icon: const Icon(Icons.event_available),
                      label: const Text('Alle in Kalender übernehmen'),
                    ),
                    Builder(
                      builder: (c) => OutlinedButton.icon(
                        onPressed: kommend.isEmpty ? null : () => dateiTeilen(c, _alle(kommend, e)),
                        icon: const Icon(Icons.share_outlined),
                        label: const Text('Teilen (.ics)'),
                      ),
                    ),
                  ]),
                ),
              ),
            ],
          );
        },
      );

  DateiDaten _alle(List<Termin> termine, TermineEinstellungen e) {
    final namen = {
      for (final s in daten.stand?.stwegs ?? const <TermineStweg>[])
        if (s.gezeigt) s.name,
    };
    return Kalenderdatei.datei(
      [for (final t in termine) t.alsKalender(erinnerung: e.erinnert(t) ? e.vorlauf.dauer : null)],
      dateiname: Kalenderdatei.dateinameAus('Termine ${namen.join(' ')}'),
      name: 'Rosenweg Termine (${namen.join(', ')})',
    );
  }
}
