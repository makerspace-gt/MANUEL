# Abläufe in n8n

Hier liegen die Workflows, die n8n für MANUEL ausführt, als JSON zum Import. n8n läuft auf unseven unter https://n8n.makerspace-gt.de ([ADR 19](../docs/adr/0019-n8n-auf-der-helpdesk-vm-betreiben.adoc)) und erreicht Ollama und SearXNG auf MANUEL über Tailscale. Die Rolle dafür liegt in [docker-compose-server](https://github.com/makerspace-gt/docker-compose-server) unter `roles/n8n`.

| Datei | Inhalt |
|---|---|
| [workflows/follow_up.json](workflows/follow_up.json) | Termin nachbereiten. Sucht jede Minute Statistik-Tickets in Repairs::Events mit dem Tag `follow-up`, entfernt ihn, zählt die Tickets des Termins wie das Blatt Eingabe und schreibt das Ergebnis als interne Notiz ins Statistik-Ticket, siehe [ADR 79](../docs/adr/0079-termin-mit-n8n-nachbereiten.adoc) |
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

## Ändern

Workflows werden hier geändert und mit `provision.sh` neu eingespielt, nicht nur in der Oberfläche von n8n. Wer in der Oberfläche etwas ausprobiert, exportiert den Workflow danach und legt ihn hier ab. Die Adresse von Zammad steht im ersten Code-Knoten „Settings“, weil n8n Umgebungsvariablen in Ausdrücken sperrt.

Erfolgreiche Läufe speichert n8n bei `follow_up.json` nicht, weil sonst jede Minute ein leerer Lauf gespeichert würde. Das Ergebnis steht ohnehin als Notiz im Ticket. Fehler bleiben 14 Tage unter Executions sichtbar.

Nach einem Termin klickt das Team im Statistik-Ticket auf das Makro „Termin nachbereiten“. Innerhalb einer Minute erscheint die Notiz. Fehlen Ergebnisse, trägt das Team sie nach und klickt das Makro noch einmal.
