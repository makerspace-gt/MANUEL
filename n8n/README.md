# Abläufe in n8n

Hier liegen die Workflows, die n8n für MANUEL ausführt, als JSON zum Import. n8n läuft auf unseven unter https://n8n.makerspace-gt.de ([ADR 19](../docs/adr/0019-n8n-auf-der-helpdesk-vm-betreiben.adoc)) und erreicht Ollama und SearXNG auf MANUEL über Tailscale. Die Rolle dafür liegt in [docker-compose-server](https://github.com/makerspace-gt/docker-compose-server) unter `roles/n8n`.

| Datei | Inhalt |
|---|---|
| [workflows/follow_up.json](workflows/follow_up.json) | Termin nachbereiten. Sucht jede Minute Statistik-Tickets in Repairs::Events mit dem Tag `follow-up`, entfernt ihn, zählt die Tickets des Termins wie das Blatt Eingabe und schreibt das Ergebnis als interne Notiz ins Statistik-Ticket, siehe [ADR 79](../docs/adr/0079-termin-mit-n8n-nachbereiten.adoc) |
| [workflows/evaluation.json](workflows/evaluation.json) | KI-Felder auswerten. Sucht jede Minute Statistik-Tickets mit dem Tag `evaluate`, friert die letzten 34 Geräte aus Repairs bis zum Stichtag ein, zählt je Feld und Art richtig, falsch positiv, falsch negativ und nachgetragen aus der Tickethistorie und schreibt Tabellen auf den Server, siehe [ADR 86](../docs/adr/0086-satz-tickets-je-auswertung-einfrieren.adoc) |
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

Im Statistik-Ticket eines Termins klickt das Team auf das Makro „KI-Felder auswerten“. Stichtag ist das Datum des Termins plus sechs Tage, der Satz sind die letzten 34 Geräte aus Repairs, die bis dahin geschlossen wurden. Beides steht im Knoten „Settings“. Dort legt `to` auch einen festen Stichtag für jeden Lauf fest. Der erste Lauf speichert die IDs, spätere Läufe zum selben Stichtag nutzen genau diese. Ein größeres `n` hängt ältere Tickets an.

Kontrolliert wird in Zammad. Wer einen Wert eines KI-Agenten oder der Websuche für falsch hält, ändert ihn im Ticket und klickt das Makro danach noch einmal.

Jeder Lauf schreibt in `/opt/containers/n8n/evaluations/` auf unseven, mit dem Stichtag vorne im Namen:

| Datei | Inhalt |
|---|---|
| `<Stichtag>_set.json` | die eingefrorenen IDs |
| `<Stichtag>_control-<Zeit>.xlsx` und `.tsv` | eine Zeile je Ticket mit Link, Titel, Art mit Schlüssel, ORA, Restarters und anstiftung, dazu je Feld der aktuelle Wert, der Wert der KI, ihre Quelle und das Ergebnis |
| `<Stichtag>_counts-<Zeit>.tsv` | Summen je Art und je Feld, getrennt nach KI-Agent, Websuche und Regel, bei der Art mit Erfolgsquote |
| `<Stichtag>_run-<Zeit>.json` | Tickets mit Nachrichten und Historie für einen erneuten Lauf der Agenten |

Die Dateien enthalten Namen und Freitext aus Tickets. Sie bleiben auf dem Server und auf dem eigenen Rechner und kommen nie in ein Repo, siehe [ADR 2](../docs/adr/0002-echte-ticketdaten-nur-lokal-auswerten.adoc). Abholen mit:

```bash
mkdir -p ~/kategorie-pruefung
scp 'root@unseven.makerspace-gt.de:/opt/containers/n8n/evaluations/2026-12-26_*' ~/kategorie-pruefung/
```

Der Workflow liest den Katalog aus `evaluations/kategorien.tsv`. Die Rolle `n8n` in docker-compose-server bindet den Ordner ein und kopiert den Katalog dorthin.

## Ändern

Workflows werden hier geändert und mit `provision.sh` neu eingespielt, nicht nur in der Oberfläche von n8n. Wer in der Oberfläche etwas ausprobiert, exportiert den Workflow danach und legt ihn hier ab. Die Adresse von Zammad steht im ersten Code-Knoten „Settings“, weil n8n Umgebungsvariablen in Ausdrücken sperrt.

Erfolgreiche Läufe speichert n8n bei `follow_up.json` nicht, weil sonst jede Minute ein leerer Lauf gespeichert würde. Das Ergebnis steht ohnehin als Notiz im Ticket. Fehler bleiben 14 Tage unter Executions sichtbar.

Nach einem Termin klickt das Team im Statistik-Ticket auf das Makro „Termin nachbereiten“. Innerhalb einer Minute erscheint die Notiz. Fehlen Ergebnisse, trägt das Team sie nach und klickt das Makro noch einmal.
