// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:rosenweg_basis/rosenweg_basis.dart';

import '../app.dart';
import '../daten.dart';
import '../erinnerung.dart';
import 'erinnerungen.dart';
import 'termin.dart';
import 'termine.dart';

/// Die App nach der Anmeldung:
///
///  * Termine: Versammlungen, Sitzungen, Wartungen, Reinigungen der eigenen
///    STWEG(s) samt Kooperation; in den Kalender uebernehmen; Ausschuss und
///    Verwaltung (Recht „STWEG-Termine“, nur ihre STWEG), Technik und
///    Praesident tragen ein, aendern, loeschen
///  * Einstellungen (Konto-Menue der Basis): Erinnerungen – wie lange
///    vorher, neue Termine melden, alle auf einmal in den Kalender
///
/// Push (FCM, sonst eigene Verbindung): jede Meldung stoesst die Abfrage an,
/// bei offener App laedt sie neu ([neueDaten]). Sonst: beim Oeffnen, bei der Rueckkehr und alle 15 Minuten laedt die
/// App neu und plant die Erinnerungen; Android/iOS zusaetzlich im
/// Hintergrund (nie auf geteilten Telefonen; nach einem Personenwechsel
/// baut RosenwegRahmen die App neu auf).
class Haupt extends StatefulWidget {
  const Haupt({super.key, required this.sitzung, this.hintergrund, this.einstellungen});
  final RosenwegSitzung sitzung;

  /// Abfrage im Hintergrund beim System anmelden (main.dart); null = nicht.
  final Future<void> Function()? hintergrund;

  /// Fuer Tests.
  final TermineEinstellungen? einstellungen;

  @override
  State<Haupt> createState() => _HauptState();
}

class _HauptState extends State<Haupt> {
  // Vorfuehrung: Einstellungen nur im Speicher, keine
  // Erinnerungen im System, nichts beim System an- oder abmelden
  late final daten = TermineDaten(
    widget.sitzung,
    einstellungen: widget.einstellungen ?? (vorfuehrungLaeuft ? TermineEinstellungen(nurImSpeicher: true) : null),
  );
  StreamSubscription<String>? _abo;
  void Function()? _abmeldenAbmelden;

  @override
  void initState() {
    super.initState();
    // Abmelden (Konto-Menue oder Einstellungen): geplante Erinnerungen weg,
    // Abfrage im Hintergrund abmelden
    if (!vorfuehrungLaeuft) {
      _abmeldenAbmelden = widget.sitzung.vorAbmelden(() async {
        await Erinnerungen.alleEntfernen();
        await HintergrundAbfrage.abmelden(widget.sitzung.app);
      });
    }
    // Meldung (Push) bei offener App: neu laden
    neueDaten.addListener(_neueDaten);
    // Laden macht BeimOeffnen (beim Start, bei der Rueckkehr, alle 15 Minuten)
    WidgetsBinding.instance.addPostFrameCallback((_) => _benachrichtigungen());
  }

  Future<void> _benachrichtigungen() async {
    try {
      await Benachrichtigung.einrichten(widget.sitzung.app);
      _abo = Benachrichtigung.angetippt.listen(_ziel);
      final z = await Benachrichtigung.startZiel();
      if (z != null) _ziel(z);
      await widget.hintergrund?.call();
      final e = await daten.einstellungen();
      if (!vorfuehrungLaeuft && (e.vorlauf.dauer != null || e.neueMelden)) await Benachrichtigung.erlaubnisFragen();
    } catch (e) {
      Protokoll.schreiben('Benachrichtigungen', e);
    }
  }

  /// Ziel einer Benachrichtigung: `termin/<schluessel>` → den Termin zeigen.
  void _ziel(String ziel) {
    if (!ziel.startsWith('termin/') || !mounted) return;
    final schluessel = ziel.substring('termin/'.length);
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => TerminSeite(daten: daten, schluessel: schluessel)));
  }

  void _neueDaten() {
    if (mounted && !vorfuehrungLaeuft) daten.laden();
  }

  Future<void> _nachfragen() async {
    await daten.laden();
    // Am Computer gibt es keine Abfrage des Systems: neue Termine melden,
    // solange die App laeuft (Android/iOS macht das der Hintergrund)
    if (!HintergrundAbfrage.vomSystem && !widget.sitzung.geteiltesTelefon && !vorfuehrungLaeuft) {
      await HintergrundAbfrage.einmal(widget.sitzung.app, termineAbfrage, sitzung: widget.sitzung);
    }
  }

  @override
  void dispose() {
    neueDaten.removeListener(_neueDaten);
    _abmeldenAbmelden?.call();
    _abo?.cancel();
    daten.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.sitzung;
    return BeimOeffnen(
      pruefen: _nachfragen,
      alle: const Duration(minutes: 15),
      child: RosenwegGeruest(
        titel: Text(s.app.name),
        logo: Padding(
          padding: const EdgeInsets.all(10),
          // Farbe nach der Person (rot, blau fuer Ausschuss/Verwaltung, gruen Technik)
          child: FarbLogo(sitzung: s, klein: true),
        ),
        aktionen: [
          IconButton(tooltip: 'Neu laden', icon: const Icon(Icons.refresh), onPressed: daten.laden),
        ],
        // Konto-Menue der Basis: Einstellungen (Erinnerungen, Kalender), Über, Abmelden
        sitzung: s,
        einstellungen: (_) => termineEinstellungen(daten),
        inhalt: TermineSeite(daten: daten),
      ),
    );
  }
}
