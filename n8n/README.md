# Abläufe in n8n

Hier liegen die Workflows, die n8n für MANUEL ausführt, als JSON zum Import. n8n läuft auf unseven unter https://n8n.makerspace-gt.de ([ADR 19](../docs/adr/0019-n8n-auf-der-helpdesk-vm-betreiben.adoc)) und erreicht Ollama und SearXNG auf MANUEL über Tailscale. Die Rolle dafür liegt in [docker-compose-server](https://github.com/makerspace-gt/docker-compose-server) unter `roles/n8n`.

| Datei | Inhalt |
|---|---|
| [workflows/follow_up.json](workflows/follow_up.json) | Termin nachbereiten. Sucht jede Minute Statistik-Tickets in Repairs::Events mit dem Tag `follow-up`, entfernt ihn, zählt die Tickets des Termins wie das Blatt Eingabe und schreibt das Ergebnis als interne Notiz ins Statistik-Ticket, siehe [ADR 79](../docs/adr/0079-termin-mit-n8n-nachbereiten.adoc) |
| [workflows/evaluation.json](workflows/evaluation.json) | KI-Felder auswerten. Sucht jede Minute Statistik-Tickets mit dem Tag `evaluate`, friert die Geräte aus Repairs mit dem Tag des Termins ein, zählt je Feld und Art richtig, falsch positiv, falsch negativ und nachgetragen aus der Tickethistorie und schreibt Tabellen auf den Server, siehe [ADR 86](../docs/adr/0086-satz-tickets-je-auswertung-einfrieren.adoc) |
| [workflows/refine_tickets.json](workflows/refine_tickets.json) | Tickets verfeinern. Startet von Hand mit dem Tag eines Termins im Knoten „set tags“, filtert wie ADR 86, nimmt nur Tickets mit eingetragenem Ergebnis und lässt je Ticket per SSH über `manuel-set-run` Details, Websuche, Details, Art und Befund laufen. Die Websuche mit SearXNG und Gufo macht dabei `set_run.rb` selbst. Die Agenten überschreiben dabei einmalig, jede Änderung bekommt einen Eintrag in der Checkliste. Tickets, deren Befund seit `done_since` aus „set tags“ von der KI geschrieben wurde, überspringt er, damit ein abgebrochener Lauf mit dem Rest weitermacht. Am Ende schreibt er die Kontrolltabelle als TSV. Braucht die SSH-Zugangsdaten „n8n to zammad“ mit dem Schlüssel aus `roles/zammad/tasks/set_run.yaml`, siehe [ADR 91](../docs/adr/0091-laeufe-am-satz-aus-n8n-per-ssh-starten.adoc) |
| [workflows/control_table.json](workflows/control_table.json) | Kontrolltabelle erzeugen. Kopie von „Tickets verfeinern“ ohne die Läufe am Satz. Startet von Hand mit den Tags im Knoten „set tags“, nimmt Repairs ohne No-show, auch ohne eingetragenes Ergebnis, und schreibt nur die TSV unter `evaluations/` mit aktuellem Wert und letztem KI-Wert je Feld, als KI zählen Agenten, Websuche und die Vorschläge aus dem Katalog. Für den Befund steht in `problem_changed`, ob nach der KI jemand geändert hat. Mit `since` in „set tags“ misst sie nur einen Lauf seit dann, etwa „Befunde umschreiben“: Sie nimmt nur Tickets mit eingetragenem Ergebnis, bei denen der Lauf ein Feld geändert oder den Befund über den Hinweis nach ADR 93 hinaus umformuliert hat, und als KI-Wert den Stand nach dem Lauf. Für die normale Kontrolle eines Satzes bleibt `since` leer. Bei mehr als 10 Tags heißt die Datei nach dem ersten und letzten. Sie ist die Eingabe für [eval/fields/control_counts.R](../eval/fields/control_counts.R), das richtig, falsch positiv und falsch negativ für Art, Stromversorgung, Alter, Baujahr und Befund zählt |
| [workflows/rewrite_problems.json](workflows/rewrite_problems.json) | Felder und Befunde neu bewerten. Startet von Hand mit allen Terminen von 2024 und 2025 im Knoten „set tags“, nimmt Repairs ohne No-show und nur mit eingetragenem Ergebnis wie „Tickets verfeinern“ und lässt je Ticket per SSH über `manuel-set-run` erst `review`, dann `rewrite` laufen. „MANUEL: Review fields“ prüft Art, Marke, Bezeichnung, Alter, Baujahr und Stromversorgung gegen das Ticket und ändert nur, was nicht stimmt, „MANUEL: Review problem“ schreibt den Befund nach den Regeln von [ADR 96](../docs/adr/0096-agenten-nach-der-kontrolle-von-2025-nachschaerfen.adoc) neu und hängt den Hinweis nach [ADR 93](../docs/adr/0093-ki-befunde-nach-ai-act-kennzeichnen.adoc) an. Beide nur, wenn die KI die Felder oder den Befund irgendwann geschrieben hat. Einen Eintrag in der Checkliste gibt es nur bei echter Änderung, beim Befund nicht für den Hinweis allein. „count tickets“ in der Schleife zeigt nach jedem Ticket den Stand, `done` von `of` bearbeitet und `to_check` davon mit geänderten Feldern oder umformuliertem Befund. Am Ende schreibt er `befunde-2024-2025_<Zeit>.tsv` unter `evaluations/` nur mit diesen Tickets zum Kontrollieren, mit allen Werten vorher und nachher, `fields_changed` nennt die geänderten Felder, `reworded` sagt, ob der Befund umformuliert wurde. `since` in „set tags“ ist der Beginn des Laufs und geht mit an `manuel-set-run`. Hat die KI den Befund seit dann geschrieben, fragt `set_run.rb` kein Modell mehr, und die Datei zeigt jeden Wert vor seiner ersten Änderung seit dann. Nach einem Abbruch also einfach neu starten. Die Historie liest `set_run.rb` selbst, n8n hält sie nicht im Speicher, ein erster Lauf mit Historie in n8n brach am 31.12.2026 an der Grenze von 1 GB ab |
| [provision.sh](provision.sh) | Erzeugt den API-Token des Agenten `n8n` in Zammad, übergibt ihn als Zugangsdaten „Zammad API“ an n8n, importiert und veröffentlicht alle Workflows und startet n8n neu. Der Token verlässt den Server nie und wird nicht angezeigt |

## Einrichten

1. Agent und Makro in Zammad anlegen, mit der Adresse von n8n in `ZAMMAD_N8N_URL` der Rolle zammad

   ```bash
   ansible-playbook unseven.yaml --tags zammad-n8n                       # Probelauf
   ansible-playbook unseven.yaml --tags zammad-n8n -e zammad_migrate=apply
   ```

   Ohne Ansible geht es mit `MANUEL_PARTS=n8n,translations MANUEL_N8N_URL=https://n8n.example.org` und `zammad/setup.rb`.

2. Zugangsdaten und Workflows an n8n übergeben

   ```bash
   n8n/provision.sh root@unseven.makerspace-gt.de
   ```

   Andere Namen der Container gehen über `ZAMMAD_CONTAINER` und `N8N_CONTAINER`.

## KI-Felder auswerten

Im Statistik-Ticket eines Termins klickt das Team auf das Makro „KI-Felder auswerten“. Der Satz sind alle Geräte aus Repairs mit demselben Tag wie das Statistik-Ticket, bei alten Terminen der Monat wie `2024-01`, bei neueren der Tag wie `2026-12-19`. Ein Tag im Knoten „Settings“ ersetzt ihn für jeden Lauf. Der erste Lauf speichert die IDs, spätere Läufe zum selben Tag nutzen genau diese, auch wenn ein Ticket den Tag verliert oder die Gruppe wechselt. Begonnen wird mit `2024-01`, danach Termin für Termin vorwärts.

Kontrolliert wird in Zammad. Wer einen Wert eines KI-Agenten oder der Websuche für falsch hält, ändert ihn im Ticket und klickt das Makro danach noch einmal.

Jeder Lauf schreibt in `/opt/containers/n8n/evaluations/` auf unseven, mit dem Tag des Termins vorne im Namen:

| Datei | Inhalt |
|---|---|
| `<Tag>_set.json` | die eingefrorenen IDs |
| `<Tag>_control-<Zeit>.xlsx` und `.tsv` | eine Zeile je Ticket mit Link, Titel, Art mit Schlüssel, ORA, Restarters und anstiftung, dazu je Feld der aktuelle Wert, der Wert der KI, ihre Quelle und das Ergebnis |
| `<Tag>_counts-<Zeit>.tsv` | Summen je Art und je Feld, getrennt nach KI-Agent, Websuche und Regel, bei der Art mit Erfolgsquote |
| `<Tag>_run-<Zeit>.json` | Tickets mit Nachrichten und Historie für einen erneuten Lauf der Agenten |

Die Dateien enthalten Namen und Freitext aus Tickets. Sie bleiben auf dem Server und auf dem eigenen Rechner und kommen nie in ein Repo, siehe [ADR 2](../docs/adr/0002-echte-ticketdaten-nur-lokal-auswerten.adoc). Abholen mit:

```bash
mkdir -p ~/kategorie-pruefung
scp 'root@unseven.makerspace-gt.de:/opt/containers/n8n/evaluations/2024-01_*' ~/kategorie-pruefung/
```

Der Workflow liest den Katalog aus `evaluations/kategorien.tsv`. Die Rolle `n8n` in docker-compose-server bindet den Ordner ein und kopiert den Katalog dorthin.

## Ändern

Workflows werden hier geändert und mit `provision.sh` neu eingespielt, nicht nur in der Oberfläche von n8n. Wer in der Oberfläche etwas ausprobiert, exportiert den Workflow danach und legt ihn hier ab. Die Adresse von Zammad steht im ersten Code-Knoten „Settings“, weil n8n Umgebungsvariablen in Ausdrücken sperrt.

Erfolgreiche Läufe speichert n8n bei `follow_up.json` nicht, weil sonst jede Minute ein leerer Lauf gespeichert würde. Das Ergebnis steht ohnehin als Notiz im Ticket. Fehler bleiben 14 Tage unter Executions sichtbar.

Nach einem Termin klickt das Team im Statistik-Ticket auf das Makro „Termin nachbereiten“. Innerhalb einer Minute erscheint die Notiz. Fehlen Ergebnisse, trägt das Team sie nach und klickt das Makro noch einmal.
