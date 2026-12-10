// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:rosenweg_basis/rosenweg_basis.dart';

import 'app.dart';
import 'attrappe.dart';
import 'erinnerung.dart';
import 'seiten/haupt.dart';

/// Abfrage im Hintergrund (Android WorkManager, iOS BGAppRefreshTask): eigener
/// Isolate, meldet still mit der bestehenden Anmeldung an, nie auf geteilten
/// Telefonen. Plant die Erinnerungen neu und meldet neue Termine.
@pragma('vm:entry-point')
void hintergrund() => HintergrundAbfrage.ausfuehren(appAngaben, termineAbfrage);

/// rosenwegStarten (rosenweg_basis): Logdatei, Fehlerfang, Anmeldung
/// (Anmeldeschirm mit Karte, QR, Konto; an Stationen still per Kerberos;
/// auf geteilten Telefonen ueber Rosenweg Geraet) und der Updater
/// (aus auf Rosenweg-Stationen und mit Rosenweg Geraet). Erst danach kommt
/// [Haupt]; sie meldet die Abfrage im Hintergrund beim System an.
///
/// [neueDaten]: Meldung bei offener App (Push).
void main() => rosenwegStarten(
      appAngaben,
      (sitzung) => Haupt(
        sitzung: sitzung,
        // Vorfuehrung: nichts beim System anmelden
        hintergrund: vorfuehrungLaeuft ? null : () => HintergrundAbfrage.anmelden(appAngaben, hintergrund),
      ),
      // Meldungen ueber FCM, sonst eigene Verbindung (rosenweg_basis docs/push.md):
      // jede Meldung stoesst die Abfrage sofort an (neue Termine, Erinnerungen);
      // bei offener App laedt die Liste neu.
      push: RosenwegPush(beiNachricht: (_) => neueDaten.value++),
      // Play-Build: „Vorführung ansehen“ mit der Attrappe (erfundene Termine,
      // kein Server); RW_ATTRAPPE=1 startet gleich die Vorfuehrung.
      vorfuehrung: RosenwegVorfuehrung(transport: Attrappe.new, text: 'Beispiel-Termine mit erfundenen Gemeinschaften'),
    );
