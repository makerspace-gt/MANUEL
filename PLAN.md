# Plan

Dieser Plan beschreibt, wie wir MANUEL vom Kauf der Hardware bis zum Verwendungsnachweis umsetzen. Die Infrastruktur dafür entsteht im Repo [it-infrastructure](https://github.com/makerspace-gt/it-infrastructure).

## Rahmenbedingungen

- **Hardware** ist ein MINISFORUM AI X1 Pro-370 mit AMD Ryzen AI 9 HX 370, Radeon 890M, XDNA-2-NPU, 64 GB DDR5 und 1 TB SSD.
- **Bewilligungszeitraum** ist vom 15.09.2026 bis 31.12.2026. Bis dahin müssen alle Ausgaben bezahlt sein.
- **Verwendungsnachweis** mit Sachbericht und zahlenmäßigem Nachweis ist bis 31.03.2027 im Förderportal der DSEE fällig. Der Sachbericht muss auch die Veröffentlichung und Kommunikation der Ergebnisse nachweisen.
- **Zweckbindung** gilt zwei Jahre nach Ende des Bewilligungszeitraums, also bis 31.12.2028.
- **Förderhinweis** mit DSEE-Logo und dem Zusatz »Gefördert durch« gehört auf alle Veröffentlichungen, also auch in dieses Repo und auf das Gerät.
- **Abweichung vom Finanzierungsplan** ist geklärt und kein Problem. Bewilligt war die Variante mit 2 TB, gekauft wurde die Variante mit 1 TB.

## Architektur

Die gesamte Infrastruktur wird neu aufgesetzt, bestehende VMs übernehmen wir nicht. Der Mini-PC steht im Makerspace hinter NAT. Zammad läuft auf der Helpdesk-VM. Beide sind über NetBird verbunden, sodass wir im Makerspace keine Ports öffnen müssen. Zammad nutzt Ollama als Anbieter für seine eingebauten KI-Funktionen. KI-Agenten in Zammad füllen die Felder im Ticket und schreiben interne Notizen. Die Wissensdatenbank von Zammad sammelt Reparaturanleitungen und zeigt passende Artikel direkt am Ticket an. n8n auf der Helpdesk-VM übernimmt nur, was außerhalb von Zammad liegt, also Nuudel, reparatur-initiativen.org und die Statistik. Auf dem Mini-PC laufen damit im Echtbetrieb nur Ollama und Open WebUI.

```
                 Makerspace (LAN)                              Internet
┌──────────────────────────────────────────────┐      ┌─────────────────────────┐
│ Mini-PC                                      │      │ Helpdesk-VM             │
│                                              │      │                         │
│  ┌──────────────┐        NetBird             │      │  ┌───────────────────┐  │
│  │ Ollama       │◄───────────────────────────┼──────┼──┤ Zammad            │  │
│  │ Sprachmodell │  nur für Helpdesk erlaubt  │      │  │ KI-Agenten        │  │
│  │ Embeddings   │◄───────────────────────────┼──────┼─┐└─────────▲─────────┘  │
│  └──────▲───────┘                            │      │ │          │ Webhooks   │
│         │                                    │      │ │┌─────────┴─────────┐  │
│  ┌──────┴───────┐                            │      │ └┤ n8n Workflows     │  │
│  │ Open WebUI   │  Prompt-Tests, später Chat │      │  └───────────────────┘  │
│  └──────────────┘                            │      │  Wissensdatenbank     │
│                                              │      └─────────────────────────┘
│  Arcane-Agent · resticker · Uptime-Kuma-Push │
│  Beszel-Agent                                │       Nuudel, Newsletter und
└──────────────────────────────────────────────┘       reparatur-initiativen.org
```

Grundsätze für den Betrieb:

- **Ein Mensch entscheidet.** MANUEL füllt Felder vor, schreibt interne Notizen und schlägt Texte vor. Die Engagierten prüfen und korrigieren die Felder während des Termins. Das ist zugleich die Qualitätskontrolle, die die Datenpotenzialanalyse empfiehlt. MANUEL antwortet nie selbst an Gäste und speichert Kontaktdaten nicht ohne Bestätigung. Seine Entwürfe sollen so gut sein, dass Engagierte sie nach dem Lesen direkt absenden können, siehe [ADR 17](docs/adr/0017-einen-menschen-entscheiden-lassen.adoc). KI-Agenten in Zammad bekommen deshalb nie die Aktion zum Versand von E-Mails oder SMS.
- **Ollama nur per VPN, Open WebUI über den NetBird-Proxy.** Ollama ist nur über NetBird für die Helpdesk-VM und Open WebUI erreichbar. Open WebUI ist über den Reverse Proxy von NetBird mit Anmeldung über authentik erreichbar, siehe [Plan für den Neuaufbau der IT](https://github.com/makerspace-gt/it-infrastructure/blob/main/PLAN.md). Bis NetBird läuft, hören alle Dienste des Mini-PCs nur auf seiner Adresse im Tailnet, und Open WebUI läuft dort zum Testen ohne Anmeldung, siehe [ADR 42](docs/adr/0042-tailscale-als-uebergang-bis-netbird-nutzen.adoc) und [ADR 47](docs/adr/0047-dienste-zum-testen-im-tailnet-oeffnen.adoc).
- **Datenschutz von Anfang an.** Löschfristen, Datenschutzhinweis und Verzeichnis von Verarbeitungstätigkeiten entstehen zusammen mit den Feldern in Zammad, siehe [Plan für den Neuaufbau der IT](https://github.com/makerspace-gt/it-infrastructure/blob/main/PLAN.md).
- **Keine personenbezogenen Daten nach außen.** Personenbezogene Daten verlassen nie unsere Systeme. Inhalte ohne Personenbezug dürfen hinaus, wenn es einen Zweck gibt, siehe [ADR 48](docs/adr/0048-keine-personenbezogenen-daten-nach-aussen-geben.adoc). Bisher gibt es drei Wege nach außen:
  - Marke und Modellbezeichnung des Geräts für die Suche nach Anleitungen über eine eigene SearXNG-Instanz und iFixit, siehe [ADR 35](docs/adr/0035-anleitungen-ueber-eine-eigene-suche-finden.adoc)
  - die Reparaturen ohne Personenbezug an Restarters.net, den Defekt erst nach der Anonymisierung, siehe [ADR 36](docs/adr/0036-reparaturen-ab-2024-an-restarters-nachmelden.adoc)
  - die von Hand anonymisierten und geprüften Tickets von 2025 und 2026, siehe [ADR 38](docs/adr/0038-ticketdaten-anonymisiert-veroeffentlichen.adoc) und [ADR 39](docs/adr/0039-nur-tickets-von-2025-und-2026-anonymisieren.adoc)

  Echte, nicht anonymisierte Ticketdaten landen nie in diesem öffentlichen Repo.
- **Code rechnet, das Modell formuliert.** Zählen, Zuordnen, Termine planen und Daten übertragen erledigen Zammad-Trigger und n8n-Workflows nach festen Regeln. Das Sprachmodell liest aus Freitext heraus, schreibt Texte und fasst zusammen.
- **Alles ist Code.** Die Einrichtung des Hosts liegt als Ansible-Rollen in it-infrastructure. Prompts, exportierte n8n-Workflows, Testsatz-Werkzeuge und Doku liegen hier. Die Konfiguration der KI-Agenten in Zammad, also Regeln und Beschreibungen der Auswahlwerte, legen wir als Kopie in prompts/ ab.

## Offene Entscheidungen

Die Empfehlungen dieser Tabelle sind inzwischen entschieden und als ADR in [docs/adr](docs/adr/README.adoc) festgehalten. Die Tabelle bleibt als Stand vom 22.10.2026 stehen. Abweichend von der Empfehlung läuft das Sprachmodell mit llama.cpp, `d3:9b` und `bge-m3` mit Ollama, siehe [ADR 25](docs/adr/0025-sprachmodell-mit-llama-cpp-und-decision-modell-mit-ollama-betreiben.adoc). Der Termin bleibt abweichend die Wartezeit des Tickets, siehe [ADR 53](docs/adr/0053-termin-in-der-wartezeit-behalten.adoc).

| Frage | Empfehlung | Alternative |
|---|---|---|
| Betriebssystem | [uCore Minimal](https://github.com/ublue-os/ucore) von Universal Blue auf Basis von [Fedora CoreOS](https://docs.fedoraproject.org/en-US/fedora-coreos/), weil es den neuesten Kernel mitbringt, der laut [Phoronix](https://www.phoronix.com/review/amd-perfopt/3) die LLM-Leistung von Radeon-iGPUs deutlich verbessert, sich atomar mit Rollback aktualisiert und zu Bluefin auf unseren Notebooks passt | Fedora Server mit gleichem Kernel, klassischer Paketverwaltung und einfacherer Anbindung an Ansible |
| Inferenz-Server | [Ollama](https://docs.ollama.com/) im Container. Vulkan und ROCm vergleichen wir im Benchmark, denn die [Ollama-Doku zu GPUs](https://github.com/ollama/ollama/blob/main/docs/gpu.mdx) führt den gfx1150 des HX 370 inzwischen auch für ROCm v7 | [llama.cpp](https://github.com/ggml-org/llama.cpp) mit [llama-swap](https://github.com/mostlygeek/llama-swap), falls Ollama die GPU schlecht nutzt. Zammad bindet es über den Anbieter Custom (OpenAI Compatible) ein |
| Anbindung an Zammad | [KI-Agenten](https://admin-docs.zammad.org/en/latest/ai/ai-agents.html) und KI-Funktionen von Zammad mit [Ollama als Anbieter](https://admin-docs.zammad.org/en/latest/ai/provider.html#ollama), das Zammad über NetBird erreicht. Zammad füllt die Felder selbst, n8n übernimmt nur Aufgaben außerhalb von Zammad | n8n-Workflows auch für die Felder, falls die Agenten nicht reichen |
| Automatisierung | [n8n selbst gehostet](https://docs.n8n.io/hosting/) auf der Helpdesk-VM neben Zammad. Dort liegen die Zugangsdaten im Rechenzentrum statt in der offenen Werkstatt, Workflows ohne Sprachmodell laufen auch bei Neustart oder Ausfall des Mini-PCs, und Traefik, resticker und Uptime Kuma sind schon eingerichtet. n8n steht unter der [Sustainable Use License](https://github.com/n8n-io/n8n/blob/master/LICENSE.md), die den Betrieb für eigene Zwecke erlaubt, aber keine Open-Source-Lizenz ist | n8n auf dem Mini-PC direkt neben Ollama |
| Anzahl der Modelle | Ein Sprachmodell für alle Aufgaben mit einem eigenen Prompt pro Aufgabe, dazu ein kleines Embedding-Modell. Zwei große Modelle passen kaum gleichzeitig in den Speicher der GPU, und jeder Wechsel kostet Ladezeit | Zusätzlich ein kleines Sprachmodell, falls der Benchmark zeigt, dass einfache Aufgaben zu lange dauern |
| Schwierige Fälle | Vorerst keine Sonderbehandlung, das Sprachmodell bearbeitet alle Tickets | Eskalation auf ein großes, langsames Modell. Das schnelle Modell bleibt Standard, das große wird auf Anforderung geladen und schreibt seine Lösung als interne Notiz. Auslöser sind ein Klick in Zammad und feste Regeln, nicht die Selbsteinschätzung des Modells. Lohnt sich nur, wenn der Testsatz einen klaren Qualitätsvorsprung zeigt. Ein Decision-Modell wie [d3](https://ollama.com/library/d3) kann vorab markieren, ob ein Ticket sicherheitsrelevant ist oder die Beschreibung nicht reicht. Die Markierung ist ein Hinweis für die Engagierten und ersetzt weder den Sicherheitshinweis im Prompt noch ihre Prüfung |
| Embedding-Modell | [bge-m3](https://ollama.com/library/bge-m3), das Zammad für Ollama [selbst empfiehlt](https://github.com/zammad/zammad/blob/develop/lib/ai/provider/ollama.rb). Es ist mehrsprachig und dient der semantischen Suche in der Wissensdatenbank | [qwen3-embedding](https://ollama.com/library/qwen3-embedding) |
| Reparaturanleitungen | [Wissensdatenbank von Zammad](https://admin-docs.zammad.org/en/latest/manage/knowledge-base.html). Zammad erzeugt Artikel aus einem Ticket und zeigt per Embedding [passende Artikel am Ticket](https://github.com/zammad/zammad/blob/develop/app/services/service/ticket/ai/related_knowledge_base_answers.rb) an | Wiki.js mit eigenem Embedding-Workflow in n8n |
| Termin im Ticket | Eigenes Datumsfeld Termin über die [Objektverwaltung von Zammad](https://admin-docs.zammad.org/en/latest/system/objects.html) statt der Wartezeit des Tickets. Dann entfällt unsere angepasste Kopie der ticket.rb, siehe [Plan für den Neuaufbau der IT](https://github.com/makerspace-gt/it-infrastructure/blob/main/PLAN.md) | Kleiner Patch als Initializer statt Kopie der ganzen Datei |
| Vernetzung und Fernzugriff | [NetBird](https://docs.netbird.io/) mit Regeln, die nur der Helpdesk-VM den Zugriff auf Ollama und nur Admins den Zugriff per SSH erlauben | Tailscale, das in uCore schon enthalten ist |
| Zugang zu Open WebUI | [Open WebUI](https://docs.openwebui.com/) über NetBird für Engagierte mit Konto | Über Traefik auf der Helpdesk-VM, die Open WebUI per NetBird erreicht |
| Startmodell | [qwen3.6:35b-a3b](https://ollama.com/library/qwen3.6:35b-a3b) mit festem Tag statt latest. Als Mixture-of-Experts-Modell sind pro Token nur etwa 3B Parameter aktiv, was bei begrenzter Speicherbandbreite zählt. Mit 23 bis 24 GB passt es in den Speicher, und es versteht auch Bilder wie Fotos von Typenschildern | Varianten mit MTP oder q8_0 und das dichte qwen3.6:27b als Vergleich im Benchmark |
| Hostname | Neuer Eintrag in der Inventardatei von it-infrastructure | |
| Testinstanz für Zammad | Test-VM, die OpenTofu nur bei Bedarf anlegt. Abgelöst durch eine Testumgebung auf MANUEL, siehe [ADR 43](docs/adr/0043-eine-testumgebung-auf-manuel-betreiben.adoc) | Direkt im Echtsystem mit eigener Testgruppe |

Laut [Zammad-Doku](https://admin-docs.zammad.org/en/latest/ai/provider.html#ollama) lässt sich Ollama direkt als KI-Anbieter mit URL und Modell eintragen. Zammad verbindet sich dabei selbst mit Ollama. Die Doku nennt keine Anmeldung oder TLS für Ollama, deshalb schützen wir den Zugang über NetBird.

Laut [Quellcode des Ollama-Anbieters](https://github.com/zammad/zammad/blob/develop/lib/ai/provider/ollama.rb) ruft Zammad Ollama über /api/generate auf, schaltet das Nachdenken ab, setzt die Temperatur auf 0 und verlangt bei Bedarf JSON. Eine Kontextlänge schickt Zammad nicht mit, die muss Ollama selbst vorgeben. Die [Agententypen](https://github.com/zammad/zammad/tree/develop/app/models/ai/agent/type) umfassen unter anderem Ticket Categorizer für Auswahlfelder auch als Baum, Ticket Text Extractor für Text, Zahlen und Auswahlwerte, Ticket Tagger und Custom AI Agent. Ein Agent wird über einen normalen Trigger ausgelöst und wendet sein Ergebnis mit denselben Aktionen wie ein Trigger an, also Feldänderungen, interne Notizen oder Webhooks. Ob unsere Zammad-Version all das schon bietet, prüfen wir in Phase 0.

## Infrastruktur

MANUEL läuft auf der neu aufgebauten IT des Vereins. Zugangs-VM mit authentik und NetBird, Helpdesk-VM mit Zammad und n8n, Erreichbarkeit nur über NetBird, Updates mit Arcane und Überwachung mit Beszel beschreibt der [Plan für den Neuaufbau der IT](https://github.com/makerspace-gt/it-infrastructure/blob/main/PLAN.md) in it-infrastructure. Für MANUEL muss davon bis zum 31.12.2026 nur Stufe 1 stehen.

## Aufgaben

Den Ablauf vom Eingang einer Anfrage bis zur Meldung zeigt das Diagramm [Weg einer Anfrage](docs/grafiken/weg-einer-anfrage.svg). Es entsteht mit [request_flow.py](docs/grafiken/request_flow.py).

| Aufgabe | Zammad | n8n |
|---|---|---|
| Geräte erfassen | Jedes Gerät bekommt ein Ticket, auch bei spontanen Gästen. Spontan ist ein Ticket, das am Tag des Termins angelegt wurde, siehe [ADR 34](docs/adr/0034-jedes-geraet-mit-ticket-und-typenschild-erfassen.adoc) | |
| Felder füllen | Ticket Categorizer für die Art des Geräts, zum Start ohne Sicherheit und mit Umstieg auf n8n bei Bedarf, siehe [ADR 40](docs/adr/0040-mit-dem-ticket-categorizer-von-zammad-beginnen.adoc). Ticket Text Extractor für Defekt, Marke, Bezeichnung und Baujahr aus Text und Foto vom Typenschild, ein Mensch bestätigt. Die Stromversorgung folgt aus der Kategorie im Katalog, nach dem ungefähren Alter fragt MANUEL in der Nachfrage beim Gast | |
| Reparaturansatz schreiben | Custom AI Agent schreibt eine interne Notiz, passende Artikel aus der Wissensdatenbank zeigt Zammad am Ticket an | |
| Lösung schreiben | Textwerkzeug macht aus Stichworten der Engagierten einen vollständigen Text | |
| Reparaturanleitungen | Artikel in der Wissensdatenbank aus einem erfolgreichen Ticket erzeugen und von Engagierten prüfen lassen | Anleitungen, Ersatzteile und Explosionszeichnungen über SearXNG und die API von iFixit nur mit Marke und Modell suchen, MANUEL wählt Links für eine interne Notiz aus, siehe [ADR 35](docs/adr/0035-anleitungen-ueber-eine-eigene-suche-finden.adoc) |
| Tickets zusammenfassen | Eingebaute Zusammenfassung | |
| Tickets verknüpfen | Verknüpfen von Hand, unterstützt durch passende Artikel und Zusammenfassung | Nur falls das nicht reicht, Kandidaten per Embedding suchen |
| Gästedaten eintragen | Custom AI Agent schreibt erkannte Kontaktdaten als interne Notiz, ein Mensch übernimmt sie | |
| Terminvorschläge | Datumsfeld Termin im Ticket | Anmeldungen der Helfenden in [Nuudel](https://nuudel.digitalcourage.de/) lesen, daraus die Zahl paralleler Reparaturen ableiten, regelmäßige Zeitslots von Gästen beibehalten, ähnliche Geräte höchstens einen Slot auseinander einplanen und den Vorschlagstext von Ollama formulieren lassen, siehe [Terminvergabe](#terminvergabe) |
| Statistik | Ergebnisfelder und Berichte, Tag `highlight` für besondere Reparaturen | Ergebnisse zählen, also gelungen, teilweise gelungen, vertagt, nicht erfolgt, abgebrochen und No-Show, Freitexte zu fehlendem Werkzeug von Ollama zusammenfassen lassen und die [Sharecard](sharecard/README.md) als Entwurf erzeugen, die ein Mensch freigibt, siehe [ADR 33](docs/adr/0033-resuemee-als-sharecard-teilen.adoc) |
| Open Repair Alliance | Felder mit den Werten der Laufzettel | Gerät über die API von Restarters.net beim passenden Event anlegen, Restarters meldet es an die Open Repair Alliance weiter. Die Geräte von 2024 bis 2026 einmal nachmelden, siehe [ADR 36](docs/adr/0036-reparaturen-ab-2024-an-restarters-nachmelden.adoc) |
| Newsletter | Feld für die Einwilligung | Gäste mit dokumentierter Einwilligung für die Neuigkeiten unserer Initiative auf reparatur-initiativen.org anmelden, die Plattform verschickt dann die Bestätigungsmail |

Zammad löst n8n über die Trigger-Aktion Webhook aus, zum Beispiel wenn ein Ticket nach dem Termin geschlossen wird.

### Terminvergabe

Das Repair Café findet in der Regel am ersten und dritten Samstag im Monat statt. Wegen Feiertagen fallen Termine auch aus, die Daten kommen deshalb aus einer gepflegten Liste und werden nicht nur berechnet. Termine laufen von 11:00 bis 14:00 Uhr im Halbstundentakt. Das sind 6 Slots, dazu kommt 14:00 Uhr nur für Kleinigkeiten wie einen Lampenschalter tauschen, erstmal nur schauen oder klären, welches Ersatzteil bestellt werden muss.

Wie viele Termine parallel möglich sind, folgt aus den Anmeldungen der Helfenden. Der Empfang schafft 6 Personen parallel, pro 3 Reparierende gibt es 1 Person als Reserve.

| Wert | Rechnung |
|---|---|
| Empfang | Parallel durch 6, aufgerundet |
| Unterstützung | Parallel durch 3, aufgerundet |
| Personen | Parallel plus Empfang plus Unterstützung |
| Termine | Parallel mal 6, mit 14:00 Uhr mal 7 |

Bei einer gegebenen Zahl an Helfenden gilt der größte Wert für Parallel, der damit auskommt.

Tickets werden 1 bis 2 Tage gesammelt und dann gemeinsam abgearbeitet. So kann der Workflow alle offenen Tickets zusammen planen, statt sie nach Eingang zu verteilen. Fälle mit Wunschzeit kommen zuerst, die übrigen folgen. Angerufen wird meist erst in der Woche vor dem Repair Café, die Zeit kann sich dabei noch ändern. Der Plan bleibt deshalb ein Vorschlag, den Menschen bestätigen.

Feste Regeln sind die Plätze pro Slot und dass 14:00 Uhr nur Kleinigkeiten bekommt. Unter den übrigen Slots gilt diese Reihenfolge:

1. Die Wunschzeit des Gastes. Bei vertagten Geräten gilt ohne neuen Wunsch die bisherige Uhrzeit, damit sich die Gäste nicht umgewöhnen müssen
2. Ähnliche Geräte liegen höchstens einen Slot auseinander, damit Gäste mitarbeiten und ihre neuen Erkenntnisse direkt weitergeben. Gleiche Geräte gehen dabei vor gleicher Oberkategorie
3. Die Termine verteilen sich über den Tag, statt den Tag von Anfang an aufzufüllen

Das System läuft mit 16 GiB UMA. Damit passen `qwen3.6:35b-a3b`, `d3:9b` und `bge-m3` zusammen auf die GPU, ein Wechsel würde sonst 13 bis 26 Sekunden kosten. Ob alle Modelle dauerhaft geladen bleiben, entscheiden wir im Betrieb.

Eine Anfrage kann mehrere Geräte nennen. Das Decision-Modell erkennt das vorab, das Sprachmodell listet die Geräte auf, und die Engagierten teilen das Ticket auf. Jedes Gerät bekommt ein eigenes Ticket, damit Slots, Ergebnis und Statistik pro Gerät stimmen. Je Gast und Repair Café bearbeiten wir ein Gerät. Der Gast bekommt dazu einen Hinweis, den MANUEL entwirft und ein Mensch schickt, weitere Geräte kommen an späteren Repair Cafés dran, siehe [ADR 41](docs/adr/0041-ein-geraet-je-gast-und-repair-cafe-bearbeiten.adoc).

Am Ende soll es für alle so bequem wie möglich sein. Im Zweifel bekommt ein Gast die Zeit, die ihm am wenigsten Umstände macht, und bestätigte Termine bleiben unverändert, wenn neu geplant wird.

Die Rechnung und die Verteilung übernimmt n8n. Vertagte Geräte bleiben im selben Ticket, jeder Termin bekommt dort ein Tag wie `2026-10-17`. Ein Gerät gilt als vertagt, wenn das Ergebnis `vertagt` oder ein Wert darunter ist und das Ticket offen ist. Sagt ein Gast ab und will sich später wieder melden, wird der Platz frei und MANUEL plant nichts Neues ein. Dazu schlägt MANUEL die übliche Antwort vor. Sie dankt fürs Bescheid geben und nennt, dass das Repair Café am ersten und dritten Samstag im Monat stattfindet. Das Ticket wird geschlossen und bekommt das Tag `obsolete`, bisher `abgelehnt`, eine Regel in Zammad löscht geschlossene Tickets mit diesem Tag nach drei Monaten. Meldet sich der Gast vorher wieder und das Ticket geht auf, greift die Löschung nicht. Wer nicht erschienen ist, muss sich neu melden. MANUEL schlägt für diese Tickets nichts vor und erinnert nicht daran. Die bisherige Uhrzeit liest der Workflow aus dem Termin im Ticket, bevor er ihn überschreibt. Das Modell braucht er dafür nicht. Das Modell liefert nur die Angaben pro Ticket, also Wunschzeit, Gerät und ob es eine Kleinigkeit ist. Eine Kleinigkeit kann trotzdem sicherheitsrelevant sein, ein Lampenschalter hängt zum Beispiel an Netzspannung.

## Anbindung an reparatur-initiativen.org

Die Plattform [reparatur-initiativen.org](https://www.reparatur-initiativen.org) der anstiftung basiert auf dem Open-Source-Projekt [mapped-repair-events](https://github.com/anstiftung/mapped-repair-events) unter GPL-3.0. Es liegt als Submodul in diesem Repo.

Entscheidung vom 08.11.2026. Reparaturen melden wir künftig über Restarters.net an die Open Repair Alliance, siehe den nächsten Abschnitt. Bei der anstiftung führen wir weiter die Termine, damit Gäste sie abonnieren können, und die Neuigkeiten. Laufzettel legen wir dort nicht mehr an, sonst zählt die Open Repair Alliance jede Reparatur doppelt. Sie bittet ausdrücklich darum, nur ein Werkzeug zu nutzen.

- **Bisher bekam die Open Repair Alliance unsere Daten über die anstiftung.** Im [Datensatz der Open Repair Alliance](https://openrepair.org/open-data/) ist die anstiftung als Datenlieferantin geführt. Den Datensatz laden wir bei Bedarf dort herunter. Er steht unter CC BY-SA 4.0 und ist mit über 100 MB zu groß für das Repo, deshalb steht er in der `.gitignore`. Ihre Einträge tragen die Kategorien von reparatur-initiativen.org. Reparaturen, die wir dort als Laufzettel melden, landen also ohne eigenen Export bei der Open Repair Alliance.
- **Laufzettel gibt es bisher nur als Webformular.** Ein Laufzettel gehört zu einem Termin und enthält unter anderem Gerät, Kategorie, Marke, Alter, Fehlerbeschreibung und das Ergebnis der Reparatur mit Gründen.
- **Die Neuigkeiten einer Initiative gibt es ebenfalls nur als Webformular.** Nach der Anmeldung verschickt die Plattform eine Mail zur Bestätigung, also ein Double-Opt-in.
- **Die vorhandene API kann nur lesen.** Sie liefert Initiativen und Statistiken und braucht einen API-Token. Schreibende Endpunkte gibt es nicht.

Ideal wären zwei neue Endpunkte, die wir der anstiftung als Beitrag zum Projekt anbieten:

- ein Endpunkt zum Anlegen von Laufzetteln für einen Termin unserer Initiative
- ein Endpunkt zum Anmelden für die Neuigkeiten einer Initiative, der wie das Webformular die Bestätigungsmail auslöst

Die API-Token sind bisher nicht an eine Initiative gebunden. Für schreibende Endpunkte müsste ein Token auf die Initiativen beschränkt sein, die er verwalten darf.

## Anbindung an Restarters.net

[Restarters.net](https://restarters.net) von The Restart Project ist Open Source und hat eine API, über die sich Geräte anlegen, ändern und löschen lassen. Die Open Repair Alliance übernimmt die Daten von dort in ihre Datensätze. Lesen geht ohne Token, Schreiben braucht einen API-Token, den die Betreiber auf Anfrage vergeben.

- **Jedes Gerät gehört zu einem Event einer Gruppe.** Wir brauchen also eine Gruppe für unser Repair Café und je Termin ein Event. Die Termine stehen dann bei der anstiftung und bei Restarters. Das ist unkritisch, weil die Open Repair Alliance Geräte zählt und keine Termine.
- **Ein Gerät hat die Felder** `category`, `item_type`, `brand`, `model`, `age`, `problem`, `notes`, `repair_status`, `spare_parts` und `barrier`. Pflicht sind nur `category` und `item_type`.
- **Restarters hat 47 eigene Kategorien.** Sie entsprechen meist einer ORA-Gruppe. Einige ORA-Gruppen gibt es dort nicht. Die Open Repair Alliance leitet sie aus dem `item_type` ab, aus `Small kitchen item ~ Blender` wird zum Beispiel Food processor. Wir senden deshalb als `item_type` den englischen Namen aus unserem [Katalog](katalog/).

| ORA-Gruppe im Katalog | Kategorie bei Restarters |
|---|---|
| die meisten Gruppen | gleichnamige Kategorie |
| Food processor | Small kitchen item |
| Hair dryer | Hair & beauty item |
| Battery/charger/adapter, Small home electrical, Large home electrical | Misc mit Strom |
| Laptop | Laptop small, medium oder large |
| Flat screen | Flat screen nach Bildschirmgröße in Zoll |
| Unpowered - Textile | Clothing/textile |
| Unpowered - Household | Hand tool oder Misc ohne Strom |
| Unpowered - Furniture, Bicycle, Jewellery | Furniture, Bicycle, Jewellery |
| Unpowered - Other | Misc ohne Strom |

Die Zuordnung stammt aus den Open Repair Data vom Juli 2026. Dort steht bei jedem Eintrag von Restarters die ursprüngliche Kategorie neben der ORA-Gruppe. Bei Laptop und Fernseher braucht Restarters die Größe, danach fragt MANUEL, wenn sie in der Nachricht fehlt.

### Stammdaten für die Felder im Ticket

Welche Daten wir je Gerät erfassen und wie sie zu den Spalten des Open Repair Data Standard werden, legt [ADR 52](docs/adr/0052-erfasste-daten-festlegen.adoc) fest. Das Manifest [ords-export.md](docs/ora/ords-export.md) beschreibt jede Spalte, die Ergebnisse bildet [result_mapping.tsv](eval/ora/result_mapping.tsv) nach der Tabelle der anstiftung ab. Die Tabelle unten bleibt als Stand vom 06.11.2026.

Die Datei [config/sql/init/database.sql](https://github.com/anstiftung/mapped-repair-events/blob/a507956b91fca2f30dd372e847f015a24138abf7/config/sql/init/database.sql) enthält die Wertelisten der Laufzettel. Sie ist die verbindliche Quelle für die Auswahlwerte in Zammad und für das JSON-Schema der Prompts. Wenn wir dieselben Werte und IDs nutzen, lassen sich Tickets ohne Nacharbeit als Laufzettel übertragen.

| Feld in Zammad | Feld im Laufzettel | Werte aus der Datenbank |
|---|---|---|
| Art des Geräts | category_id | Tabelle categories mit 407 Kategorien als Baum mit Oberkategorien wie Haushaltsgeräte oder Fahrrad. Jede Kategorie verweist auf eine Kategorie des Open Repair Data Standard |
| Marke | brand_id | Tabelle brands mit 1.328 Marken. Unbekannte Marken legt der Laufzettel als neue Marke an |
| Bezeichnung | device_name | Freitext |
| Baujahr | device_age | Alter in Jahren, berechnet aus dem Baujahr |
| Stromversorgung | power_supply | mit Netzteil, 230 V, Batterie, Akku, ohne Kabel (Mechanik) |
| Defekt | defect_description | Freitext bis 1.000 Zeichen |
| Lösung | kein eigenes Feld | Wird bei der Übertragung an den Defekt angehängt, zusammen höchstens 1.000 Zeichen. Der Open Repair Data Standard beschreibt Fehler und Lösung ebenfalls in einem Feld |
| Fehler gefunden | defect_found | ja, nein |
| Ergebnis | defect_found_reason | erfolgreich abgeschlossen, vertagt, nicht erfolgt, Abbruch weil das Gerät nicht mehr genutzt werden darf |
| Grund für die Vertagung | repair_postponed_reason | Hilfsmittel oder Zubehör fehlt, Ersatzteilbesorgung durch Besucher, Ersatzteilbesorgung durch Reparateur |
| Grund, warum nicht repariert | no_repair_reason | zum Beispiel hat noch Garantie, Ersatzteil nicht erhältlich, Ersatzteil zu teuer, Gesamtaufwand zu hoch, Öffnung des Gerätes nicht möglich |
| Grund für den Abbruch | device_must_not_be_used_anymore | technisch nicht möglich, nicht betriebssicher |

Die Tabelle form_field_options_extra_infos ordnet jedem Ergebnis den Status und das Reparaturhindernis des Open Repair Data Standard zu. Diese Abbildung übernimmt die anstiftung, wir müssen sie nicht selbst pflegen.

Für unsere eigene Statistik braucht Zammad zusätzlich den Wert nicht erschienen. Den gibt es im Laufzettel nicht, solche Tickets werden nicht übertragen.

Das Ergebnis in Zammad ist ein Baum und weicht von database.sql ab, Stand 06.11.2026. Für die Übertragung brauchen wir deshalb eine feste Zuordnung.

| Stufe | Nur in Zammad | Nur in database.sql |
|---|---|---|
| Ergebnis | `No-Show`, `gelungen`, `teilweise gelungen` | `erfolgreich abgeschlossen` |
| Vertagt weil | `Ersatzteilbesorgung durch Gast`, `Ersatzteilbesorgung durch Repair Café`, `Gerät nicht komplett`, `zu lange Wartezeit` | `Ersatzteilbesorgung durch Besucher`, `Ersatzteilbesorgung durch Reparateur` |
| Nicht erfolgt weil | `Fehler nicht gefunden` | `Sonstiges` |
| Abbruch weil | keine Unterwerte | `technisch nicht möglich`, `nicht betriebssicher` |

Auch die Kategorien in database.sql sind nicht aktuell. Das Formular auf reparatur-initiativen.org zeigt am 06.11.2026 `Elektro divers` statt `Elektro Sonstiges` und enthält `3D-Drucker` und `3D-Stift`, die in database.sql fehlen. Bei der Stromversorgung bietet es `mit Netzteil`, `230 V`, `Batterie`, `Akku` und `ohne Kabel (Mechanik)` an. Als Quelle für die Auswahl in Zammad gilt deshalb die Liste im Formular. Das Formular erlaubt außerdem unter `Kategorie nicht vorhanden?` eine eigene Unterkategorie mit Oberkategorie und Namen ab 3 Zeichen, ebenso `Marke nicht vorhanden?` für neue Marken. Passt keine Kategorie sicher, schlägt MANUEL deshalb eine neue Unterkategorie vor, statt eine unpassende zu wählen. Ein Mensch bestätigt sie.

Die Kategorienliste enthält Dopplungen. Marken stehen neben Gattungen wie `Sodastream` und `Wassersprudler`, Schreibweisen wie `Fön` und `Föhn`, und 21 Namen stehen unter mehreren Oberkategorien. Welche gleichwertig sind, halten wir in [eval/decision/equivalents.tsv](eval/decision/equivalents.tsv) fest. Die Gattung geht vor, die Marke kommt ins Feld Marke. Die Liste besprechen wir mit der anstiftung, weil ihr die Kategorien gehören.

Unsichere Einordnungen klärt ein Mensch mit einer Zahl. Liegt die Sicherheit unter 70 Prozent, schreibt MANUEL eine interne Notiz mit drei bis fünf nummerierten Vorschlägen ins Ticket, und Engagierte antworten etwa mit `2`. Die Grundlage steht in der [Einordnung](docs/einordnung.md), Schritt 10. Das gilt für den Weg über n8n. Zum Start am 05.12.2026 ordnet der Ticket Categorizer von Zammad ohne Sicherheit ein, siehe [ADR 40](docs/adr/0040-mit-dem-ticket-categorizer-von-zammad-beginnen.adoc).

Die Kategorie ist mehr als ein Feld für die Statistik. Von ihr hängen die Artikel aus der Wissensdatenbank, der Reparaturansatz und die passenden Helfenden ab. Eine falsche Kategorie schickt die Reparatur in die falsche Richtung. Aus dem Stabmixer wird ein Spielzeug, aus dem Akku-Ladegerät ein CD-Player. Nicht jeder Fehler wiegt gleich. Bleibt er in derselben ORA-Gruppe, etwa Standmixer statt Mixer, passen die Vorschläge meist trotzdem. Landet er in einer anderen Gruppe, sind sie wertlos oder irreführend. Deshalb messen wir beides getrennt, und unsichere Fälle fragt MANUEL lieber nach, als sie einzutragen. Damit Beschreibungen und Synonyme die Verwechslungen verringern, gibt es den [Katalog](katalog/).

Die Ersatzteilwerte sind nur anders benannt und lassen sich direkt zuordnen, ebenso `gelungen` und `erfolgreich abgeschlossen`. Offen sind `teilweise gelungen`, die beiden zusätzlichen Gründe für die Vertagung, `Fehler nicht gefunden`, das in database.sql vermutlich dem Feld defect_found entspricht, und die Gründe für den Abbruch.

Die Kategorien legen wir in Zammad als Baumauswahl an, die der Ticket Categorizer direkt füllt. Mit 407 Kategorien wird sein Prompt lang, deshalb muss die Kontextlänge in Ollama groß genug sein. Reicht das nicht, beschränken wir den Agenten auf die Kategorien, die im Repair Café tatsächlich vorkommen. Alle 1.089 Einträge des Katalogs sind zu viele. Welche Liste der Categorizer bekommt, entscheidet ein Vorabtest an den 745 geprüften Tickets. Die 1.328 Marken passen nicht sinnvoll in eine Auswahl. Die Marke bleibt deshalb ein Textfeld, das der Ticket Text Extractor füllt. Beim Anlegen des Laufzettels sucht n8n den passenden Eintrag in der Markenliste.

Die Datei ist ein Stand zur Installation der Plattform. Ob sie mit den Listen auf reparatur-initiativen.org übereinstimmt, klären wir mit der anstiftung. Ein lesender API-Endpunkt für Kategorien und Marken würde den Abgleich vereinfachen.

### Erkenntnisse aus der Datenpotenzialanalyse

Die Hausarbeit [Datenpotenzialanalyse des Repair Café Gütersloh](https://codeberg.org/igami/datenpotenzialanalyse-repairc-cafe-gt) aus dem Wintersemester 2021/22 hat unsere Laufzettel ausgewertet. Sie liegt als Submodul in diesem Repo und steht unter CC BY 4.0. Für MANUEL sind vor allem diese Punkte aus Kapitel 4.2 und 5 wichtig:

- **Zusätzliche Felder.** Bisher wird nicht erfasst, ob eine Reparatur wieder aufgenommen wurde und wie lange sie gedauert hat. Wer repariert hat, brauchen wir für die Erfolgskennzahl aus dem Antrag zu Reparaturen durch Gäste und neue Engagierte. Das steht im Owner des Tickets, bei Reparaturen durch den Gast selbst ist es der Agent Gast, siehe [ADR 32](docs/adr/0032-kennzahlen-der-erprobung-erheben.adoc).
- **Werbung durch.** Ein Feld, wie Gäste vom Repair Café erfahren haben, zeigt, welche Werbung wirkt.
- **Datensparsamkeit.** Eine Adresse der Gäste ist nie nötig. Eine Kontaktmöglichkeit per E-Mail oder Telefon reicht, wenn ein neuer Termin nötig ist oder ein Newsletter gewünscht wird. Falls das Geschlecht abgefragt wird, dann mit mehr als zwei Möglichkeiten.
- **Qualitätskontrolle.** Die Laufzettel wurden oft unvollständig oder falsch ausgefüllt. Wenn die Daten schon während des Termins erfasst werden, lassen sich Lücken sofort nachfragen. Genau dabei kann MANUEL mit Vorschlägen für die Felder helfen.
- **Wiederkehrende Fehler.** Die Zahl unterschiedlicher Fehler ließ sich stark eingrenzen. Für häufige Fehler lohnen sich Reparaturanleitungen in der Wissensdatenbank, damit Gäste selbst reparieren können.
- **Austausch mit dem Netzwerk.** Die Hausarbeit empfiehlt, die Erkenntnisse zur Kategorisierung der Fehler mit dem Netzwerk Reparatur-Initiativen zu besprechen. Das passt zu den geplanten Endpunkten in mapped-repair-events.

## Gedanken für die Prompts

- **Ein Prompt pro Aufgabe.** Jede Aufgabe aus der Tabelle bekommt einen eigenen Prompt. Bei den Agenten in Zammad sind das Rolle, Anweisung, Extraktionsregeln und Beschreibungen der Auswahlwerte. Eine Kopie liegt in prompts/, wird in Git versioniert und vor jeder Änderung gegen den Testsatz gemessen.
- **Rolle und Leserschaft klar benennen.** Das Modell unterstützt Ehrenamtliche im Repair Café des Makerspace Gütersloh auf Einstiegs-Level. Die Leser haben wenig Vorkenntnisse. Die Texte sind auf Deutsch, in einfacher Sprache und mit einer festgelegten Anrede.
- **Hilfe zur Selbsthilfe.** Wir machen keine Auftragsarbeit. Ein Reparaturansatz beschreibt deshalb Schritte zum Mitmachen und nennt das nötige Werkzeug und mögliche Ersatzteile. Das liefert nebenbei Daten dazu, welches Werkzeug fehlt.
- **Sicherheit zuerst.** Bei Netzspannung, Akkus, großen Kondensatoren wie in Mikrowellen oder Netzteilen und bei Gasgeräten gehört immer ein Sicherheitshinweis dazu. Im Zweifel verweist das Modell an eine Fachperson.
- **Nichts erfinden.** Weiß das Modell etwas nicht, schreibt es unbekannt statt zu raten. Marke, Bezeichnung und Baujahr übernimmt es nur, wenn sie im Text oder auf einem Foto stehen.
- **Feste Wertelisten.** Die erlaubten Werte entsprechen den Auswahlfeldern in Zammad, die Geräteart orientiert sich an den Kategorien von reparatur-initiativen.org, die die anstiftung auf den Open Repair Data Standard abbildet. Die Agenten in Zammad bekommen die Werte samt Beschreibungen aus den Feldern. Gute Beschreibungen der Werte sind deshalb Teil des Prompts. Ruft n8n Ollama selbst auf, erzwingt es das Format als [strukturierte Ausgabe](https://ollama.com/blog/structured-outputs) und prüft die Antwort, bevor etwas gespeichert wird.
- **Ticketinhalte sind Daten, keine Anweisungen.** Gäste schreiben frei, und ein Text kann wie eine Anweisung an das Modell aussehen. Der Prompt grenzt den Ticketinhalt klar ab. Das Modell löst selbst keine Aktionen aus. Welche Aktionen ein Agent ausführen darf, legen wir in Zammad fest, bei n8n entscheiden feste Regeln.
- **Datensparsamkeit.** Jeder Prompt bekommt nur die Teile eines Tickets, die er braucht. Kontaktdaten sieht nur der Prompt zum Eintragen von Gästedaten.
- **Kurz und intern.** Vorschläge sind interne Notizen für Engagierte, knapp und in Stichpunkten. Sie enthalten keine Zusagen an Gäste.
- **Beispiele und Kontext mitgeben.** Gute Beispiele aus dem pseudonymisierten Testsatz zeigen dem Modell, was erwartet wird. Passende Artikel aus der Wissensdatenbank, gefunden per Embedding, verbessern Diagnose und Reparaturansatz.
- **Denkmodus und Temperatur.** Zammad schaltet das Nachdenken ab und setzt die Temperatur auf 0. Das passt zum Füllen von Feldern. Nur bei Aufrufen aus n8n können wir beides je Aufgabe wählen, für Texte zum Beispiel eine etwas höhere Temperatur.

## Phasen

### Phase 0 Vorbereitung bis zur Lieferung

- [x] DSEE über die Variante mit 1 TB statt 2 TB informieren, die Abweichung ist geklärt, siehe Rahmenbedingungen
- [x] Gerät bestellen und Rechnung vor dem 31.12.2026 bezahlen
- [x] Offene Entscheidungen oben treffen, festgehalten als ADR
- [ ] Zammad-Version auf helpdesk prüfen. Ollama-Anbieter, Ticket Categorizer, Ticket Text Extractor und Embeddings für die Wissensdatenbank müssen vorhanden sein, sonst vorher auf die passende Version aktualisieren. Die Testinstanz auf MANUEL läuft mit 7.2.2. Dort sind am 13.11.2026 der Anbieter Ollama, Ticket Categorizer und Ticket Text Extractor vorhanden, und Categorizer, Prompt-Vorlagen und Anbieter gleichen `quellen/zammad`
- [ ] Im neuen Zammad die Kopie der ticket.rb durch den Initializer [keep_pending_time.rb](zammad/keep_pending_time.rb) ersetzen, damit der Termin in der Wartezeit bei einer Antwort erhalten bleibt, siehe [ADR 53](docs/adr/0053-termin-in-der-wartezeit-behalten.adoc). Der Kopie im Helpdesk aus Zammad 7.1 fehlen Teile von 7.2
- [ ] Zammad-Benutzer für MANUEL mit API-Token anlegen, beschränkt auf die Gruppe des Repair Cafés
- [x] Neue Felder Alter in Jahren, Angabe zum Alter und Festgestellter Defekt nach [ADR 52](docs/adr/0052-erfasste-daten-festlegen.adoc) in der Testinstanz mit `zammad/setup.rb` anlegen, Defekt heißt dort künftig Defekt laut Anmeldung. Für Ware ohne Marke steht `Generic`
- [x] Im echten Zammad die Felder mit [zammad/setup.rb](zammad/README.md) anlegen und danach die alten deutschen Felder mit `zammad/migrate_fields.rb` übernehmen, am 17.12.2026, siehe [ADR 58](docs/adr/0058-felder-des-bestehenden-zammad-uebernehmen.adoc). Die Art des Geräts kommt aus dem Katalog nach ADR 13
- [x] Felder, Auswahlwerte und Makros als Ruby-Dateien unter [zammad/](zammad/README.md) ablegen, damit sie sich in der Testinstanz und bei anderen Initiativen einspielen lassen. Am 13.11.2026 in der Testinstanz geprüft
- [x] Einrichtung englisch mit deutscher Übersetzung, mit Gruppe Repairs und Untergruppe Requests und den Rollen Repair Agent und Repair Coordinator, ohne den Namen Repair Café, mit Gast statt Kunde, nachnutzbar per docker compose ohne eigene Einstellungen, siehe [zammad/README.md](zammad/README.md). Am 14.11.2026 in der Testinstanz geprüft
- [x] Im echten Zammad Repair Café in Repairs umbenennen, Repair Café Anfragen als Untergruppe Requests darunter verschieben und die Rollen in Repair Agent und Repair Coordinator umbenennen, am 17.12.2026
- [ ] Rechte der beiden Rollen mit dem Team abstimmen. Wer Repair Coordinator ist, macht Empfang, Termine und Statistik. Artikel der Wissensdatenbank bearbeiten beide Rollen
- [x] Im echten Zammad das Feld „VDE 0701/0702 geprüft“ von ja und nein auf leer, empfohlen, ja und nein umstellen. Es steht bisher per Standard auf nein, sein Wert belegt also keine Prüfung. Am 17.12.2026 durch das Feld `safety_test` ersetzt
- [x] Im echten Zammad die Felder für Spenden und Bedarf im Statistik-Ticket jedes Termins anlegen, am 17.12.2026
- [ ] Im echten Zammad die Makros „Vorschlag hilfreich“ und „Vorschlag nicht hilfreich“ mit Tags anlegen, in der Testinstanz mit `zammad/setup.rb` erledigt, siehe [ADR 32](docs/adr/0032-kennzahlen-der-erprobung-erheben.adoc)
- [ ] Für jeden Auswahlwert eine kurze Beschreibung hinterlegen, weil die Agenten sie als Kontext nutzen
- [ ] Zusätzliche Felder aus der Datenpotenzialanalyse anlegen, also Dauer der Reparatur, wieder aufgenommen und Werbung durch. Wer repariert hat, steht im Owner. „Werbung durch“ und das Geburtsjahr gibt es laut Export schon am Gast
- [ ] Mit der anstiftung klären, ob database.sql dem aktuellen Stand der Kategorien und Marken auf reparatur-initiativen.org entspricht
- [ ] Der anstiftung vorschlagen, die Kategorie mit dem abwertenden Namen in Radiorekorder umzubenennen, siehe [ADR 12](docs/adr/0012-keine-abwertenden-begriffe-verwenden.adoc)
- [x] Feld für die Einwilligung in den Newsletter, gibt es laut Export vom 15.11.2026 schon am Gast als `newsletter_repair_cafe`, dazu eine Übersicht
- [x] Über [Core Workflows](https://admin-docs.zammad.org/en/latest/system/core-workflows.html) nur die Felder zeigen, die gebraucht werden. [core_workflows.rb](zammad/core_workflows.rb) zeigt die Gerätefelder in Repairs und Requests, Spenden und Bedarf nur in Events, am 15.11.2026 in der Testinstanz geprüft, siehe [ADR 60](docs/adr/0060-ablaeufe-des-bestehenden-zammad-als-code-uebernehmen.adoc)
- [ ] [Übersichten](https://admin-docs.zammad.org/en/latest/manage/overviews.html) für das Repair Café anlegen, etwa Termine des nächsten Repair Cafés und offene Reparaturen
- [x] Löschfristen in Zammad, laut Export vom 15.11.2026 schon als geplante Aufgaben umgesetzt. Tickets des Repair Cafés nach 3 Jahren, Anfragen nach 3 Monaten, alte Gäste über die Datenschutz-Löschung
- [ ] Hausordnung mit den Hinweisen der Partner abgleichen, Liste in [docs/house_rules_review.md](docs/house_rules_review.md). Gelesen ist die anstiftung, offen sind Repair Café International, Restart Project und Open Repair Alliance. Das Team entscheidet über Aushang, Haftungsbegrenzung und Versicherung
- [ ] Kurzen Datenschutzhinweis für Gäste schreiben, der auch die Unterstützung durch ein lokales Sprachmodell nennt. Zusammen mit der Hausordnung aus [zammad/texts/](zammad/texts/house_rules.de.md) prüfen und veröffentlichen. Vorschläge zu Hinweis, Verzeichnis und Verschlüsselung der SSD in [docs/privacy_review.md](docs/privacy_review.md)
- [ ] Gastfelder Hausordnung, Fördermitgliedschaft, Geburtsjahr, Newsletter und Werbung durch ins Verzeichnis von Verarbeitungstätigkeiten aufnehmen. Vorschlag für das Team, beim Einverständnis zur Hausordnung statt ja oder nein Datum und Art der Bestätigung zu speichern, also Empfang oder Mail mit Ticketnummer
- [ ] Altlasten bei den Signaturen im echten Zammad aufräumen, die Demo-Signatur von Zammad und eine Kopie. Die Signatur des Repair Café liegt als [signature.de.html](zammad/texts/signature.de.html) im Repo
- [ ] Texte der Checkliste in [zammad/texts/](zammad/texts/checklist.de.txt), die Eingangsbestätigung und die Nachfrage beim Terminvorschlag mit dem Team abstimmen, dann die Mails in Zammad einschalten, siehe [ADR 60](docs/adr/0060-ablaeufe-des-bestehenden-zammad-als-code-uebernehmen.adoc)
- [ ] MANUEL in das Verzeichnis von Verarbeitungstätigkeiten aufnehmen, mit Zweck, verarbeiteten Feldern, lokaler Verarbeitung auf dem Mini-PC und Speicherdauer der Prompts in Ollama und Open WebUI
- [ ] Standort, Stromversorgung und LAN-Anschluss im Makerspace klären
- [ ] Namen in der Tabelle [Rollen](#rollen) eintragen

### Phase 0b Voraussetzungen aus dem IT-Plan

- [ ] Stufe 1 aus dem [Plan für den Neuaufbau der IT](https://github.com/makerspace-gt/it-infrastructure/blob/main/PLAN.md) umsetzen, also Zugangs-VM mit authentik, NetBird und Vaultwarden und Helpdesk-VM mit Zammad

### Phase 0c Eigenes Image

Die Images werden mit cosign signiert. Ohne den Schlüssel schlägt der Build fehl. cosign ist im Devcontainer enthalten. Die Befehle stammen aus der [README des image-template](https://github.com/ublue-os/image-template/blob/main/README.md).

- [x] Schlüsselpaar ohne Passwort im Wurzelverzeichnis des Repos erzeugen, weil GitHub Actions keinen passwortgeschützten Schlüssel nutzen kann

```bash
COSIGN_PASSWORD="" cosign generate-key-pair
```

- [x] Privaten Schlüssel als Secret `SIGNING_SECRET` im Repo hinterlegen, entweder in den Repo-Einstellungen unter Secrets and variables und Actions oder mit der GitHub CLI

```bash
gh secret set SIGNING_SECRET < cosign.key
```

- [x] Privaten Schlüssel zusätzlich in Vaultwarden ablegen und danach `cosign.key` lokal löschen. `cosign.key` steht in der `.gitignore` und darf nie committet werden
- [x] Öffentlichen Schlüssel committen und pushen

```bash
git add cosign.pub
git commit -m "add cosign.pub"
git push
```

- [x] Im Reiter Actions auf GitHub prüfen, dass der Build erfolgreich durchläuft und das Image unter `ghcr.io/makerspace-gt/manuel` erscheint
- [x] Sichtbarkeit des Pakets in der GitHub Container Registry auf öffentlich stellen

### Phase 1 Grundsystem

- [ ] Gerät inventarisieren, Rechnung und Fotos für den Verwendungsnachweis ablegen
- [ ] Aufkleber mit DSEE-Logo und »Gefördert durch« anbringen
- [ ] BIOS aktualisieren, Neustart nach Stromausfall aktivieren, UMA-Speicher für die GPU einstellen. Am 23.11.2026 Neustart nach Stromausfall auf `Always On` und UMA vorerst auf 48 GiB, spätestens seit dem 02.12.2026 auf 32 GiB, siehe Tabelle in [docs/inbetriebnahme.md](docs/inbetriebnahme.md). Offen ist nur das Update des BIOS
- [x] Butane-Datei mit Hostname, Zeitzone und automatischem Wechsel auf unser Image in butane/manuel.bu ablegen
- [x] Image so erweitern, dass es unserem cosign-Schlüssel vertraut und signierte Updates prüft
- [ ] Öffentliche SSH-Schlüssel der Admins in butane/manuel.bu eintragen
- [ ] Fedora CoreOS mit der daraus erzeugten Ignition-Datei installieren, siehe butane/README.md
- [x] Mit rpm-ostree status prüfen, dass das System auf dem signierten Image läuft, am 21.11.2026 `ostree-image-signed:docker://ghcr.io/makerspace-gt/manuel:latest`
- [ ] SSD verschlüsseln, weil der Mini-PC in der offenen Werkstatt steht. Fedora CoreOS kann das bei der Installation über die Butane-Datei mit LUKS und dem Schlüssel im TPM einrichten, siehe [Fedora-CoreOS-Doku zu Storage](https://docs.fedoraproject.org/en-US/fedora-coreos/storage/). Testen, ob das mit dem Wechsel auf unser Image zusammenspielt
- [ ] Automatische Updates und Neustartfenster festlegen, zum Beispiel nachts um 02:00 wie bei unseren anderen Servern
- [x] Prüfen, ob Python für Ansible vorhanden ist, und es sonst per rpm-ostree nachinstallieren
- [ ] Host in it-infrastructure aufnehmen und den Arcane-Agenten ausrollen, für Ollama und Open WebUI mit automatischen Updates
- [ ] resticker einrichten und das Volume mit den Modellen vom Backup ausschließen, weil sich Modelle jederzeit neu laden lassen
- [ ] Push-Monitor in Uptime Kuma anlegen
- [ ] Kanal für die Meldungen an die Admins festlegen, E-Mail ist der Favorit, und `/etc/manuel/notify.env` einrichten, siehe [ADR 44](docs/adr/0044-admins-ueber-wartung-informieren.adoc)
- [ ] Beszel-Agenten ausrollen und Alarme für Plattenplatz, Arbeitsspeicher und Temperatur anlegen
- [ ] NetBird-Client auf dem Mini-PC einrichten, auf uCore per rpm-ostree oder als Container mit Host-Netzwerk
- [ ] Startreihenfolge in systemd festlegen, sodass NetBird vor Docker läuft
- [x] Image mit WLAN über Freifunk bereitstellen und MANUEL neu starten. Danach prüfen, dass `ip route` die Standardroute über `wlp194s0` zeigt, `tailscale status` MANUEL direkt statt über ein Relay verbindet und SSH und Cockpit aus dem Freifunk-Netz nicht erreichbar sind, siehe [ADR 80](docs/adr/0080-ueber-freifunk-ins-internet.adoc). Am 23.12.2026 mit dem Image vom selben Tag erledigt. Die Standardroute für IPv4 und IPv6 geht über `wlp194s0` mit OWE, SSH und Cockpit sind aus dem Freifunk-Netz über IPv4 und IPv6 zu. Gufo lud über das WLAN mit 104 Mb/s, über das LAN vorher mit 56 Mb/s. Der Laptop verbindet direkt, das echte Zammad nur über das Relay in Nürnberg, weil sein Knoten im Tailnet keine eigenen Endpunkte meldet
- [ ] Zugriffsregeln in NetBird anlegen, sodass die Helpdesk-VM nur den Port von Ollama und Admins nur SSH erreichen
- [ ] Toolbox `manuel-r` für die Auswertung mit R auch auf MANUEL anlegen, wie im Kopf von [eval/r/Containerfile](eval/r/Containerfile), siehe [ADR 49](docs/adr/0049-daten-mit-r-auswerten.adoc). Auf dem Laptop läuft sie seit 14.11.2026
- [x] Image vom 14.11.2026 bereitgestellt und MANUEL neu gestartet, der Start nach Tailscale greift
- [x] Image vom 15.11.2026 mit [keep_pending_time.rb](zammad/keep_pending_time.rb) und Elasticsearch für die Wissensdatenbank bereitgestellt, MANUEL neu gestartet und `zammad-compose up -d` ausgeführt. Die Einrichtung lief ohne Änderung, Elasticsearch antwortet, und der Initializer ist eingebunden

### Phase 2 Inferenz

- [x] GPU-Stack prüfen mit vulkaninfo und Zugriff auf /dev/dri im Container, Ollama und llama.cpp laufen mit Vulkan und `--device /dev/dri`, siehe [Inbetriebnahme](docs/inbetriebnahme.md) Schritt 4 und [Benchmarks](docs/benchmarks.md)
- [x] Speicherzuteilung für die GPU über UMA und GTT-Limit testen und dokumentieren, Ergebnis 16 GiB UMA ohne Kernel-Parameter, siehe docs/benchmarks.md
- [ ] Rolle ollama in it-infrastructure anlegen und den Port nur an die NetBird-Adresse binden, weil Ollama keine Anmeldung kennt und Docker die Firewall des Hosts umgeht
- [ ] Prüfen, dass Ollama aus dem LAN und dem Gäste-WLAN des Makerspace nicht erreichbar ist
- [x] Kontrollieren, dass Modelle wirklich auf der GPU laufen und nicht auf der CPU, `ollama ps` zeigt `100% GPU`, siehe [Inbetriebnahme](docs/inbetriebnahme.md) Schritt 4. Der Alarm in Beszel folgt mit dem Agenten
- [ ] Leistungsprofil und TDP im BIOS auf Dauerbetrieb einstellen und den Einfluss auf die Geschwindigkeit messen
- [ ] Vulkan und ROCm mit llama-bench vergleichen. Die [Ollama-Doku zu GPUs](https://github.com/ollama/ollama/blob/main/docs/gpu.mdx) führt gfx1150 für ROCm v7, ältere [Erfahrungen im Framework-Forum](https://community.frame.work/t/amd-rocm-does-not-support-the-amd-ryzen-ai-300-series-gpus/68767) waren gemischt. Für Vulkan braucht der Container die Gruppe render und für Angaben zum Grafikspeicher die Capability cap_perfmon
- [x] `OLLAMA_IGPU_ENABLE=1` setzen, im Container gesetzt seit Schritt 4 der [Inbetriebnahme](docs/inbetriebnahme.md). Ollama verwirft integrierte AMD-GPUs standardmäßig und lässt nur gfx1151 zu, siehe [discover/runner.go](https://github.com/ollama/ollama/blob/main/discover/runner.go). Ohne die Variable läuft auf dem HX 370 mit gfx1150 alles unbemerkt auf der CPU
- [x] `OLLAMA_CONTEXT_LENGTH` fest auf etwa 32768 setzen, im Container auf 32768 gesetzt. Zammad schickt keine Kontextlänge mit, und Ollama wählt sonst je nach erkanntem Grafikspeicher 4K, 32K oder 256K, siehe [envconfig/config.go](https://github.com/ollama/ollama/blob/main/envconfig/config.go). Bei 4K würden lange Prompts wie der des Ticket Categorizer still abgeschnitten
- [ ] `OLLAMA_KEEP_ALIVE` hoch setzen, damit das Modell beim Repair Café nicht nach 5 Minuten Pause entladen wird, und `OLLAMA_MAX_LOADED_MODELS` so wählen, dass Sprach- und Embedding-Modell gleichzeitig geladen bleiben
- [x] Startmodell [qwen3.6:35b-a3b](https://ollama.com/library/qwen3.6:35b-a3b) laden
- [x] UMA und GTT-Limit so einstellen, dass die GPU deutlich mehr als 24 GB nutzen darf
- [x] Embedding-Modell [bge-m3](https://ollama.com/library/bge-m3) laden und prüfen, dass es zusammen mit dem Sprachmodell in den Speicher passt
- [x] Wechselzeit zwischen schnellem und großem Modell messen, mit Modell im Zwischenspeicher und nach einem Neustart
- [x] Geschwindigkeit messen und mit qwen3.6:35b-a3b-mtp-q4_K_M, qwen3.6:35b-a3b-q8_0 und qwen3.6:27b vergleichen, Ergebnisse in docs/benchmarks.md festhalten
- [x] Sprachmodell auf Gufo mit Qwen4 umstellen, zwei Sitzungen mit je 32768 Tokens, Ollama maskiert und bereit, Zammad mit der Verbindung „MANUEL Gufo“, siehe [ADR 81](docs/adr/0081-sprachmodell-mit-gufo-und-qwen4-betreiben.adoc)
- [ ] Image mit `gufo.container` bereitstellen und danach die Kopie unter `/etc/containers/systemd/gufo.container` auf MANUEL löschen, weil sie die Datei aus dem Image verdeckt
- [x] Open WebUI auf Gufo unter `http://manuel:8080/v1` umstellen, am 23.12.2026 mit der Adresse im Tailnet, Ollama dort ausgeschaltet, siehe [Inbetriebnahme, Schritt 7.3](docs/inbetriebnahme.md)
- [x] Gufo auf eine Sitzung ohne RAM-Cache stellen, nachdem am 23.12.2026 zwei Sitzungen und der Cache den Grafikspeicher füllten und jede Anfrage scheiterte, Lasttest mit Prompts von 30.000 Tokens bestanden, siehe [ADR 81](docs/adr/0081-sprachmodell-mit-gufo-und-qwen4-betreiben.adoc)
- [x] Gufo am 24.12.2026 auf 65536 Tokens Kontext gestellt, weil opencode mit 32768 Tokens immer wieder verdichtete, Lasttest mit Prompts von 60.000 Tokens bestanden, siehe [ADR 81](docs/adr/0081-sprachmodell-mit-gufo-und-qwen4-betreiben.adoc)
- [x] Cache von Gufo auf der NVMe ins Repo übernommen, eingerichtet am 24.12.2026 von Cord direkt auf MANUEL, mit `tmpfiles.d` für den Besitzer UID 1000, siehe [ADR 81](docs/adr/0081-sprachmodell-mit-gufo-und-qwen4-betreiben.adoc)
- [x] Websuche in Open WebUI über SearXNG immer an, Seiten per `fetch_url` gekürzt auf 20.000 Zeichen, siehe [ADR 83](docs/adr/0083-websuche-in-open-webui-ueber-searxng.adoc)
- [ ] Prüfen, ob UMA mit 512 MiB und mehr GTT für Gufo besser passt, wie es die Doku von Gufo empfiehlt. Seit dem 23.12.2026 dringlicher, weil mit 32 GiB neben dem Modell kein Platz für den Cache und eine zweite Sitzung bleibt. Braucht das BIOS und einen Neustart
- [ ] Optional die NPU mit [AMD Lemonade](https://github.com/lemonade-sdk/lemonade) ausprobieren

### Phase 3 Prompts und Tests

- [ ] Rolle open-webui anlegen und Konten über authentik einrichten, sobald NetBird läuft. Bis dahin läuft Open WebUI im Tailnet ohne Anmeldung, siehe [ADR 47](docs/adr/0047-dienste-zum-testen-im-tailnet-oeffnen.adoc)
- [ ] Testsatz aus abgeschlossenen Repair-Café-Tickets exportieren und pseudonymisieren, nur lokal speichern
- [ ] Extraktionsregeln und Anweisungen für die Agenten sowie die Textwerkzeuge nach den Gedanken oben in prompts/ ablegen
- [x] Skript in eval/ schreiben, das Modelle und Prompts gegen den Testsatz laufen lässt
- [ ] Bewertungskriterien festlegen, zum Beispiel richtige Kategorie und Nützlichkeit des Vorschlags aus Sicht der Engagierten
- [x] Decision-Modell d3 an deutschen Beispiel-Tickets prüfen, vor allem das Kriterium sicherheitsrelevant. Übersehene Fälle wie Mikrowelle, Akku, Netzspannung und Gas zählen schwerer als Fehlalarme, die Schwelle wird danach gewählt
- [ ] Schnelles und großes Modell am Testsatz vergleichen und entscheiden, ob sich die Eskalation lohnt
- [ ] Aufwertung des Datensatzes je Modell messen, also Füllgrad und Treffer an den gepflegten Feldern mit [eval/enrich](eval/enrich/enrich.py), siehe [ADR 70](docs/adr/0070-aufwertung-des-datensatzes-je-modell-messen.adoc). Ausgangslage vom 16.11.2026 und Probelauf mit 8 Tickets vom 20. und 21.11.2026 liegen vor, `qwen3.6:35b-a3b` bleibt das Hauptmodell. Volle Läufe und die Stichprobe von Hand sind Kür und folgen nach dem Start des Echtbetriebs
- [ ] Beim Repair Café im November Vorschläge live in Open WebUI unter http://manuel:3000 testen und Rückmeldungen sammeln, mit den anonymisierten Tickets nach [ADR 39](docs/adr/0039-nur-tickets-von-2025-und-2026-anonymisieren.adoc) und nie mit Angaben von Gästen
- [ ] Etherpad nach der Runde mit Anmerkungen zur Fallstudie abschalten, also Funnel aus, Container und Daten löschen, siehe [ADR 71](docs/adr/0071-etherpad-voruebergehend-fuer-anmerkungen-des-teams.adoc). Vorher die Anmerkungen über die API lesen und zum Prüfen zusammenstellen
- [ ] Einordnung der Gefahren überarbeiten. Das Repair Café schaut sich alles an, was Gäste bringen. Seit dem 15.11.2026 hält das Feld `hazards` die Art der Gefahr fest, mit Vorgabe aus dem Katalog, siehe [ADR 56](docs/adr/0056-gefahren-am-geraet-festhalten.adoc). Offen ist, ob ein Agent oder ein Workflow die Vorgabe ins Ticket schreibt und wie das Kriterium für `d3:9b` dazu passt
- [ ] Das Team entscheidet, ob wir bei Geräten mit Lebensgefahr bei Fehlfunktion nur einfache Fehler wie einen Akkuwechsel beheben, siehe [ADR 57](docs/adr/0057-lebenswichtige-geraete-nur-bei-einfachen-fehlern-reparieren.adoc)
- [ ] Bildverständnis des Hauptmodells mit llama.cpp einrichten, dafür braucht es eine Projektor-Datei (mmproj), siehe [ADR 23](docs/adr/0023-qwen3-6-als-hauptmodell-nutzen.adoc)
- [ ] Auslesen von Fotos vom Typenschild mit dem Hauptmodell an Beispielfotos testen, ein Mensch bestätigt die Felder, siehe [ADR 34](docs/adr/0034-jedes-geraet-mit-ticket-und-typenschild-erfassen.adoc)
- [ ] Spalte „spontan“ im Blatt Eingabe der Statistik anlegen, damit die [Sharecard](sharecard/README.md) spontane Gäste zeigt
- [x] Gemeinsame Hilfsfunktion für `lauf.json` schreiben, bevor der Vorabtest läuft, siehe [ADR 27](docs/adr/0027-laeufe-reproduzierbar-festhalten.adoc) und [eval/lauf.py](eval/lauf.py)
- [x] Vorabtest des Ticket Categorizer. Seinen Prompt aus `quellen/zammad` lokal an den geprüften Tickets nachstellen und kürzere Listen vergleichen, etwa A-Einträge, A- und B-Einträge und ORA-Gruppen, siehe [ADR 40](docs/adr/0040-mit-dem-ticket-categorizer-von-zammad-beginnen.adoc). Ergebnis vom 13.11.2026 in Schritt 17 von [docs/einordnung.md](docs/einordnung.md), mit der besten Liste A und B sind 17,5 Prozent der Einträge falsch
- [x] Das Team entscheidet über den Umstieg nach ADR 40, weil der Vorabtest über der Grenze von 5 Prozent liegt. Dazu gehört, ob die Einordnung am 05.12. schon über n8n mit `d3:9b` und Rückfrage läuft, ob der Categorizer mit A und B trotzdem startet, weil am Termin jemand jede Art prüft, oder ob die Art bis dahin von Hand eingetragen wird. Am 21.11.2026 entschied das Team, mit dem Categorizer und A und B zu starten. Am Termin prüft jemand jede Art, dazu kommt die Prüfung mit `d3:9b` nach [ADR 68](docs/adr/0068-art-des-geraets-mit-d3-pruefen.adoc), siehe [ADR 40](docs/adr/0040-mit-dem-ticket-categorizer-von-zammad-beginnen.adoc)

### Phase 4 Anbindung an Zammad

- [ ] In der Testinstanz unter AI und Providers Ollama mit der NetBird-Adresse des Mini-PCs und qwen3.6:35b-a3b als Modell eintragen, siehe [Zammad-Doku](https://admin-docs.zammad.org/en/latest/ai/provider.html#ollama)
- [ ] Prüfen, dass der Status des Anbieters nach der ersten Anfrage grün ist
- [ ] bge-m3 als Embedding-Modell beim Anbieter eintragen. Seit dem Wechsel auf Gufo am 23.12.2026 fehlt es, Zammad warnt bei den Anbietern und sucht in der Wissensdatenbank nach Wörtern. Bleibt bis zum Start der Wissensdatenbank leer, vorher `bge-m3` in Ollama nur auf der CPU und EmbeddingGemma 2 mit `gufo serve embedding` messen, siehe [ADR 81](docs/adr/0081-sprachmodell-mit-gufo-und-qwen4-betreiben.adoc)
- [ ] Speicherverbrauch von Elasticsearch in Beszel beobachten, weil dort auch die Vektoren der semantischen Suche liegen. Die Zammad-Rolle erlaubt bisher 4 GB
- [x] Whisper und den Dienst aus [category_check/](category_check/README.md) auf MANUEL für das echte Zammad öffnen, nur auf der Tailnet-Adresse, seit dem 17.12.2026
- [x] Container mit Tailscale neben dem echten Zammad ausrollen und prüfen, dass es Ollama, Whisper und die Geräteart erreicht, am 17.12.2026, siehe [ADR 42](docs/adr/0042-tailscale-als-uebergang-bis-netbird-nutzen.adoc)
- [ ] Regel im Tailnet von `"*"` auf `autogroup:member` ändern und prüfen, dass das echte Zammad auf MANUEL nichts anderes erreicht, siehe [ADR 47](docs/adr/0047-dienste-zum-testen-im-tailnet-oeffnen.adoc)
- [x] Anbieter mit `qwen3.6:35b-a3b` und `qwen4:35b-a3b` im echten Zammad eintragen, die Zusammenfassung läuft seit dem 17.12.2026
- [ ] Zusammenfassung auf die Gruppen des Repair Café beschränken
- [ ] Zeiten absprechen, in denen andere Projekte auf MANUEL rechnen, damit Zammad nicht warten muss
- [ ] `MANUEL_CATEGORY_CHECK_URL` im echten Zammad setzen. Nach den ersten Terminen die Tags `category-differs` zählen, siehe [ADR 68](docs/adr/0068-art-des-geraets-mit-d3-pruefen.adoc)
- [x] Agenten für Art des Geräts und Defekt laut Anmeldung mit Makro und ausgeschaltetem Trigger bauen, am 17.12.2026 lokal geprüft, siehe [ADR 75](docs/adr/0075-geraet-und-defekt-auf-klick-erkennen.adoc)
- [x] Trigger „Repairs: Gerät und Defekt erkennen“ im echten Zammad einschalten, am 18.12.2026
- [ ] Makro „Gerät und Defekt erkennen“ im echten Zammad ausrollen und ausprobieren, danach über den Trigger entscheiden
- [x] Agent für Marke, Bezeichnung, Alter und Stromversorgung und feste Regel für Strom, Gefahren und Prüfung bauen, am 17.12.2026 lokal geprüft, siehe [ADR 76](docs/adr/0076-strom-gefahren-und-pruefung-aus-dem-katalog-vorschlagen.adoc)
- [ ] Mit dem Team klären, für welche Geräte die Prüfung nach VDE 0701 empfohlen sein soll, bisher bei 230 V
- [ ] Nach den ersten zwei Terminen mit MANUEL, am 19.12.2026 und 16.01.2027, den Anteil falscher Kategorien zählen. Ab 5 Prozent oder auf Wunsch des Teams auf n8n mit `d3:9b` und Rückfrage umsteigen, siehe [ADR 40](docs/adr/0040-mit-dem-ticket-categorizer-von-zammad-beginnen.adoc)
- [x] Custom AI Agent für den Reparaturansatz mit Nachfragen bei zu wenig Angaben, als Code in [agents.rb](zammad/agents.rb), am 15.11.2026 an einer Nähmaschine getestet, siehe [ADR 61](docs/adr/0061-loesungsansatz-eine-woche-vor-dem-termin-schreiben.adoc)
- [ ] Custom AI Agent für erkannte Kontaktdaten anlegen, er schreibt nur interne Notizen
- [ ] Trigger anlegen, die die Einordnung bei neuen Tickets auslösen und den Reparaturansatz, sobald ein Ticket `next-event` bekommt, ohne `spam`, `no-info`, `delete`, `obsolete` und `EUReCA`, siehe [ADR 61](docs/adr/0061-loesungsansatz-eine-woche-vor-dem-termin-schreiben.adoc)
- [ ] Prüfen, dass kein Agent und kein Trigger von MANUEL E-Mails oder SMS an Gäste verschickt. Die Regeln aus [workflows.rb](zammad/workflows.rb) für Eingangsbestätigung, Nachfrage, Absage und Erinnerung schreiben Gästen, sie sind feste Texte ohne Modell und beim Anlegen aus, siehe [ADR 60](docs/adr/0060-ablaeufe-des-bestehenden-zammad-als-code-uebernehmen.adoc)
- [ ] Gegen die Testinstanz auf der Test-VM testen
- [ ] Ollama in Zammad auf der Helpdesk-VM als Anbieter eintragen und Agenten und Trigger ins Echtsystem übernehmen, in der Reihenfolge unter [Übernahme ins bestehende Zammad](zammad/README.md#übernahme-ins-bestehende-zammad). Anbieter und Categorizer legt [ai.rb](zammad/ai.rb) an
- [ ] Prüfen, dass Vorschläge von MANUEL im Ticket gut erkennbar sind und Engagierte sie mit wenigen Klicks übernehmen oder korrigieren können, auch auf Tablet und Smartphone
- [ ] Beim Repair Café im Dezember im Echtbetrieb einsetzen und Rückmeldungen zu den Notizen sammeln
- [ ] Falls sich die Eskalation lohnt, Auslöser in Zammad anlegen und Anfragen in n8n in eine Warteschlange stellen, weil immer nur eine Anfrage gleichzeitig läuft
- [ ] Ablauf am Empfang anpassen, jedes Gerät bekommt ein Ticket mit dem Tag des Termins, siehe [ADR 34](docs/adr/0034-jedes-geraet-mit-ticket-und-typenschild-erfassen.adoc)
- [ ] Stromversorgung aus der Kategorie im Katalog setzen und das ungefähre Alter in der Nachfrage beim Gast erfragen
- [ ] Im echten Zammad dem vorhandenen Agenten Gast den Login `guest` geben, bevor `zammad/setup.rb` läuft, sonst legt die Einrichtung einen zweiten an. Wer repariert hat, ist der Owner, bei Reparaturen durch den Gast selbst der Agent Gast, siehe [ADR 32](docs/adr/0032-kennzahlen-der-erprobung-erheben.adoc)
- [ ] KI-Rückmeldung von Zammad an den KI-Agenten prüfen und den Export unter KI, Feedback & Logs testen. Die Doku nennt sie nur für KI-Funktionen wie den Schreibassistenten, davon hängt Kennzahl 3 ab, siehe [ADR 32](docs/adr/0032-kennzahlen-der-erprobung-erheben.adoc)
- [ ] Auswahl des Categorizer um die C-Einträge erweitern, die in unseren Tickets vorkommen, mit einem täglichen Job im Scheduler von Zammad, und ins echte Zammad bringen, siehe [ADR 84](docs/adr/0084-auswahl-des-categorizer-um-genutzte-eintraege-erweitern.adoc)
- [ ] KI-Felder aus der Tickethistorie zählen, siehe [ADR 85](docs/adr/0085-korrekturen-der-art-aus-der-tickethistorie-zaehlen.adoc) und [ADR 86](docs/adr/0086-satz-tickets-je-auswertung-einfrieren.adoc)
  - [ ] Workflow `n8n/workflows/evaluation.json` mit eingefrorenem Satz, alle Geräte aus Repairs mit dem Tag des Termins, ab `2024-01` Termin für Termin vorwärts, Makro „KI-Felder auswerten“ am Statistik-Ticket
  - [ ] Je Lauf Kontrolltabelle als xlsx und tsv und Summen je Kategorie und Feld auf unseven, Abholen per `scp`
  - [ ] Mount für die Dateien in `roles/n8n` von docker-compose-server
  - [ ] Erfolgsquote je Kategorie in die Summen aufnehmen
- [ ] Art erst nach den Details bestimmen, Categorizer mit Marke und Bezeichnung im Kontext, siehe [ADR 87](docs/adr/0087-art-nach-den-details-bestimmen-und-details-per-websuche-ergaenzen.adoc)
- [ ] Websuche in n8n für Art, Alter, Stromversorgung und Schreibweise der Marke, `n8n/workflows/web_details.json`, siehe ADR 87
- [ ] Erneuter Lauf der Agenten am eingefrorenen Satz mit `eval/categorizer/vorabtest.py`, vor jedem Rollout
  - [ ] Später eine Übersicht je Art und Seiten in der Wissensdatenbank für markante Defekte
- [ ] Die Korrekturen aus der Prüfung vom 27.12.2026 ins echte Zammad übernehmen, sonst zählen sie nicht in der Historie

### Phase 5 Wissensdatenbank und n8n

- [ ] Wissensdatenbank in Zammad für Reparaturanleitungen einrichten und aus erfolgreichen Reparaturen Artikel erzeugen, die Engagierte vor der Veröffentlichung prüfen. Weitere Artikel entstehen aus der Statistik der Open Repair Alliance, aus anderen Quellen und aus dem Wissen des Modells. Jeder nennt seine Quellen, und jede Änderung gibt ein Mensch frei. Erstdiagnose und Reparaturansatz speisen sich vorrangig aus diesen Artikeln, siehe [ADR 22](docs/adr/0022-reparaturanleitungen-in-der-wissensdatenbank-von-zammad-sammeln.adoc)
- [ ] Rolle n8n in it-infrastructure für die Helpdesk-VM anlegen, siehe [n8n-Doku zum Selbsthosten](https://docs.n8n.io/hosting/), hinter Traefik mit Anmeldung und mit Sicherung per resticker
- [ ] Workflow für Statistik bauen, der Ergebnisse zählt, Freitexte zu fehlendem Werkzeug zusammenfasst, Spenden und Bedarf aus dem Statistik-Ticket in `Repairs::Events` liest, die Geräte eines Termins über den Datums-Tag findet und die Reparierenden je Termin aus den Ownern in Zammad zählt, ohne den Agenten Gast, der die Reparaturen durch Gäste zählt
- [ ] Workflows als JSON nach n8n-workflows/ exportieren
- [ ] Mit der anstiftung per Issue in mapped-repair-events klären, ob sie schreibende Endpunkte für Laufzettel und Neuigkeiten annehmen würde. Dazu fragen, ob die API auch vergangene Termine einer Initiative mit Event-ID liefern kann, bisher gibt es nur kommende
- [ ] Event-IDs der anstiftung vor jedem Termin mit [anstiftung_events.py](eval/ora/anstiftung_events.py) sichern, die Karte zeigt nur Termine ab dem laufenden Monat. Die IDs von 2019 bis Dezember 2026 sind am 14.11.2026 aus dem Webinterface übernommen
- [ ] Felder in Zammad auf die Felder der Laufzettel abbilden, damit die Daten ohne Nacharbeit übertragbar sind
- [ ] Endpunkte in mapped-repair-events umsetzen und als Pull Request einreichen
- [ ] Workflow bauen, der nach dem Repair Café die Geräte über die API von Restarters.net meldet, siehe [ADR 14](docs/adr/0014-reparaturen-ueber-restarters-melden.adoc)
- [ ] Bei der Open Repair Alliance unter openrepair@therestartproject.org anfragen, ob wir als eigener Datenpartner direkt im Format von ORDS liefern können, wie Repair Café Denmark und Toronto. Wir würden gern als eigener Partner in den Daten erscheinen. Gefragt wird auch nach Takt, nach dem Weg über Restarters, nach den 30 alten Einträgen über die anstiftung und ob eine Zuordnungstabelle von `item_type` zur ORA-Gruppe hilft. Je nach Antwort werden [ADR 14](docs/adr/0014-reparaturen-ueber-restarters-melden.adoc) und ADR 36 überarbeitet
- [x] Export als CSV mit den Spalten des Standards bauen, unabhängig vom Weg der Meldung, siehe [ords_export.R](eval/ora/ords_export.R). Muster mit 469 Reparaturversuchen von 2024 bis 2026 liegt lokal
- [ ] Problem auf Deutsch aus Defekt laut Anmeldung, festgestelltem Defekt und Lösung zusammensetzen, lokal ins Englische übersetzen und den Link zum Artikel der Wissensdatenbank anhängen, nach [ADR 52](docs/adr/0052-erfasste-daten-festlegen.adoc)
- [ ] Marken mit der Tabelle aus ords-extra korrigieren, mit einer eigenen Liste der Ausnahmen für Fehlgriffe wie Teufel zu Tefal, die Originalmarke bleibt erhalten, siehe ADR 52. Die Muster für Produkte aus ords-extra nutzt die Gruppe als Prüfung, wo sie nicht zur ORA-Gruppe im Katalog passen
- [ ] Felder und Werte der Plattformen weiter nach Import, Tidy und Transform aufbereiten, siehe [docs/fields/README.md](docs/fields/README.md). Als Nächstes `eval/fields/tidy.R`, dann `transform.R` mit der Anwendung der Marken und ein Rezept `just fields`
- [x] Katalog durchsehen, die 11 offenen Einträge für Restarters und alle Einträge der Klassen A und B in neun Blöcken am 15.11.2026, siehe [ADR 55](docs/adr/0055-katalog-in-bloecken-durchsehen.adoc)
- [ ] Generalprobe nach [ADR 73](docs/adr/0073-generalprobe-mit-dem-ganzen-backup.adoc) in der Testinstanz:
  - [ ] Rollen `resticker` und `zammad` mit Wiederherstellung in it-infrastructure, Zugangsdaten des alten Backups im Vault
  - [ ] Backup einspielen, Wege nach außen aus
  - [ ] Felder anpassen mit `setup.rb` und den vier Migrationsskripten
  - [ ] Felder exportieren, vorher
  - [ ] Categorizer und Agenten über alle Tickets der Gruppen des Repair Café
  - [ ] Felder exportieren, nachher
  - [ ] Richter prüft die Werte
  - [ ] Michael prüft alle Werte in der TSV-Datei
  - [ ] Bei Auffälligkeiten weitere Prompts oder Modelle
- [ ] Im echten Zammad `migrate_tags.rb` als Probelauf ausführen, Daten für Klimawoche und Repair Day 2024 in `zammad/legacy_tags.tsv` entscheiden, dann mit `MANUEL_MIGRATE=apply`, siehe [ADR 62](docs/adr/0062-datums-tags-und-monatsuebersichten-automatisch-pflegen.adoc). Das Löschen ungenutzter Tags erst nach Durchsicht des Logs mit `MANUEL_TAG_CLEANUP=apply` einschalten
- [ ] Postfach nach [ADR 65](docs/adr/0065-postfach-archivieren-und-aufbewahrung-begrenzen.adoc) einrichten, also die Regel aus [mail/sieve/](mail/sieve/repair-cafe.sieve) bei lima-city eintragen und den Ordner Gesendet prüfen, `MANUEL_SENT_BCC` und `MANUEL_SPAM_FOLDER` im echten Zammad setzen und den Timer für [imap_retention.py](mail/imap_retention.py) über it-infrastructure auf der Helpdesk-VM einrichten, mit dem Passwort aus Vaultwarden
- [ ] Im echten Zammad `migrate_contacts.rb` als Probelauf ausführen, die Liste unklarer Nummern durchsehen, dann mit `MANUEL_MIGRATE=apply`, siehe [ADR 63](docs/adr/0063-kontaktdaten-und-eingangswege-uebernehmen.adoc). Auswertungen, die den Kanal lesen, kennen danach auch `web` und `walk-in`
- [ ] Klassen A, B und C in `eval/categorizer/abc.tsv` nach den Zusammenfassungen neu berechnen, dann den Vorabtest so wiederholen, wie Zammad fragt, mit Temperatur 0,3 und dem Schlüssel als Label, weil die Art des Geräts ein Baum-Feld ist (ADR 59). Varianten sind der Name allein und Name mit Beschreibung in der Beschreibung der Option
- [ ] Zustimmung des Teams einholen und im Repo [repair-cafe](repair-cafe) des Teams den Ordner `Statistik/ords` mit CSV, Manifest, `tableschema.json` und `LICENSE` mit CC BY-SA 4.0 anlegen und veröffentlichen, sobald das Feld problem anonymisiert gefüllt ist, siehe [ADR 51](docs/adr/0051-reparaturdaten-nach-ords-oeffentlich-bereitstellen.adoc). Klären, ob für 2024 nur das Feld Defekt anonymisiert wird
- [ ] Nachmeldung der Geräte von 2024 bis 2026 an Restarters nach Freigabe der Vorschau senden, aber erst nach der Antwort der ORA, damit nichts doppelt gezählt wird, siehe [ADR 36](docs/adr/0036-reparaturen-ab-2024-an-restarters-nachmelden.adoc)
- [ ] SearXNG in it-infrastructure auf der Helpdesk-VM einrichten und den Workflow für die Suche nach Anleitungen bauen, siehe [ADR 35](docs/adr/0035-anleitungen-ueber-eine-eigene-suche-finden.adoc)
- [ ] Im echten Zammad `MANUEL_EVENT_REMINDER_FROM` setzen, `migrate_press.rb` übernimmt die Trigger „Pressemitteilung …“ in die Organisation Presse, siehe [ADR 66](docs/adr/0066-pressemitteilung-und-beitraege-aus-vorlagen.adoc). Hashtags in `zammad/texts/social_announcement.de.md` und `sharecard/templates/` mit dem Team abstimmen
- [ ] Workflow für die Sharecard bauen, der die Zahlen aus Zammad holt, Spenden und Bedarf aus dem Statistik-Ticket in `Repairs::Events`, Highlights über den Tag `highlight` findet und die Karte als Entwurf ans Team schickt
- [ ] Workflow für Terminvorschläge bauen, der Anmeldungen in Nuudel auswertet
- [ ] Problem, Lösung und Befund nach [ADR 50](docs/adr/0050-problem-loesung-und-befund-mit-drei-agenten-erfassen.adoc) erfassen, sobald das Team den Vorschlag annimmt. Stufe 1, das Problem aus der Anmeldung, geht schon ohne n8n
- [x] Spracherkennung mit whisper.cpp auf MANUEL getestet, `large-v3-turbo` über Vulkan, 18,7 Sekunden Sprache in 1,2 Sekunden, 1,6 GB, siehe [ADR 64](docs/adr/0064-voicemails-lokal-transkribieren.adoc)
- [x] Makro „Aufnahmen transkribieren“ im echten Zammad ausrollen und an einer Voicemail ausprobieren, am 17.12.2026
- [x] Makro „Kontaktdaten übernehmen“ im echten Zammad ausrollen und an einem Anruf und einer Anfrage über das Kontaktformular ausprobieren, am 17.12.2026, siehe [ADR 63](docs/adr/0063-kontaktdaten-und-eingangswege-uebernehmen.adoc)
- [x] Trigger „Kontaktdaten beim Eingang übernehmen“ einschalten, wenn das Makro sich bewährt hat, am 18.12.2026
- [ ] Voicemails nur lokal mit dem Transkript von sipgate vergleichen, danach entscheidet das Team, ob sipgate nicht mehr transkribiert und der Trigger „Voicemail ohne Nachricht ignorieren“ aus geht
- [ ] Workflow bauen, der eine Sprachnachricht der Engagierten in Text umwandelt und daraus die Lösung als Vorschlag schreibt, danach den Befund mit Einordnung der Schilderung und, wo es eine Liste gibt, der Fehlerart aus den Quests der Open Repair Data
- [ ] Workflow für den Newsletter bauen, der nur Gäste anmeldet, für die Engagierte den Wunsch im Feld zur Einwilligung vermerkt haben. Die KI-Agenten dürfen dieses Feld nie setzen. Übermittelt wird nur die E-Mail-Adresse, der Endpunkt löst die Bestätigungsmail aus, jede Übermittlung erscheint einmalig als interne Notiz im Ticket und Fehler werden gemeldet

### Phase 6 Abschluss und Veröffentlichung

- [ ] Nach etwa einem Jahr Echtbetrieb auswerten, welche C-Einträge Engagierte von Hand gewählt haben, und häufige in die Liste für MANUEL aufnehmen, siehe [ADR 55](docs/adr/0055-katalog-in-bloecken-durchsehen.adoc)
- [ ] Kennzahlen aus dem Antrag erheben, also Reparaturquote, Reparaturen durch Gäste und neue Engagierte, Rückmeldungen zu Vorschlägen und gemeldete Reparaturen. Nach jedem Termin mit [eval/indicators/indicators.py](eval/indicators/indicators.py) aus einem Export zählen, Stand vor MANUEL in [baseline.csv](eval/results/indicators/baseline-2026-11-22/baseline.csv) nach [ADR 32](docs/adr/0032-kennzahlen-der-erprobung-erheben.adoc)
- [ ] Weitere Zahlen über die Zeit erheben, also Geräte je reparierender Person und Termin sowie Geräte je Gast, und vertagte Geräte über die Tags der Termine verfolgen, also wie viele wiederkommen, nach wie vielen Terminen und mit welchem Ergebnis
- [ ] Alle paar Monate die Läufe mit neuen Modellen wiederholen und mit den Messungen von [Artificial Analysis](https://artificialanalysis.ai/) einordnen, damit MANUEL laufend besser wird
- [ ] Dokumentation in docs/ vervollständigen, sodass andere Reparaturinitiativen MANUEL nachbauen können
- [ ] MANUEL als Fallstudie in [case-study](case-study/manuel.adoc) dokumentieren, mit Methodik, Benchmarks, Quellen und Ergebnissen nach dem Vorbild der [Datenpotenzialanalyse](https://codeberg.org/igami/datenpotenzialanalyse-repairc-cafe-gt/src/commit/cf02f276f6a473529921b643a62e77b6ec245550/README.md), siehe [ADR 30](docs/adr/0030-rahmen-der-fallstudie-festlegen.adoc). Sie entsteht vom Groben zum Feinen
  - [x] Stufe 1 im November 2026, Gliederung, Stichpunkte je Kapitel und Quellen. Die Durchsicht durch das Team steht aus
  - [ ] Stufe 2 im November und Dezember 2026, Reihenfolge der Absätze, Abbildungen und fehlende Daten wie Läufe für das Beispiel k04. Erledigt sind die Abbildungen zu Strom, Sharecard, Alter, Abdeckung und Verfahren der Einordnung. Offen sind Benchmarks, das Schema der Filterkaffeemaschine, vertagte Geräte und die Meldelücke über Termine
  - [ ] Stufe 3 von Dezember 2026 bis Februar 2027, ausformulieren, zuerst die Kapitel 2, 5, 6 und 9, dann parallel zur Erprobung die Kapitel 7 bis 10
  - [ ] Stufe 4 im März 2027, Zusammenfassung, Abstract auf Englisch, Gegenlesen durch das Team und Version 1.0 mit dem Sachbericht. Dann zeigt `{repo}` in der Fallstudie auf das Tag der Version statt auf main, damit alle Links auf Code Permalinks werden
- [ ] Eigenständige compose.yaml als Beispiel für Nachnutzende bereitstellen
- [ ] Im Build-Workflow mit [syft](https://github.com/anchore/syft) eine SBOM des Images erzeugen und sie mit cosign als [Attestation](https://docs.sigstore.dev/cosign/verifying/attestation/) an das Image hängen, damit Nachnutzende Bibliotheken und Lizenzen prüfen können
- [ ] Dateien nach [REUSE](https://reuse.software/) mit SPDX-Angaben zu Lizenz und Urheber kennzeichnen, weil das Repo CC0 und Apache 2.0 mischt
- [ ] DSEE-Logo mit »Gefördert durch« in die README aufnehmen
- [ ] Ergebnisse veröffentlichen, zum Beispiel auf unserer Website, im Netzwerk Reparatur-Initiativen der anstiftung und in den sozialen Medien
  - [x] MANUEL auf der Mitgliederversammlung des FSuB e.V. am 12.11.2026 vorgestellt
- [ ] Belege der Veröffentlichung für den Sachbericht sammeln, für die Vorstellung beim FSuB e.V. etwa Einladung, Tagesordnung oder Protokoll
- [ ] Verwendungsnachweis bis 31.03.2027 im Förderportal einreichen

## Nebenwege, geparkt bis nach dem Start

Diese Punkte sind angefangen oder nützlich, aber Kür. Sie warten, bis der Echtbetrieb am 05.12.2026 läuft, damit sie keine Zeit vom kritischen Weg nehmen.

- Volle Läufe aller 813 Tickets nach [ADR 70](docs/adr/0070-aufwertung-des-datensatzes-je-modell-messen.adoc) mit Strom und eine Stichprobe von Hand, um den Richter zu prüfen
- Weitere Modelle außerhalb von Ollama. Qwen3.8-Flash-Next und LFM2.5-24B-A2B sind im Probelauf getestet und kommen für den Betrieb nicht in Frage. Die Dateien liegen noch auf MANUEL unter `/var/lib/manuel/models/` und können weg
- Test mit 32 GB und ein höheres GTT-Limit, siehe Ausblick
- Stufe 2 der Fallstudie, Nachmeldung an Restarters, Workflow für die Sharecard

## Ausblick

- **Zuschuss für Ersatzteile.** Ein Reparaturbonus für Ersatzteile aus dem Repair Café gilt für Gäste aus Gütersloh derzeit nicht, die Lage fasst [kaputt.de](https://blog.kaputt.de/reparaturbonus-2026-alle-bundeslaender-staedte-antraege-im-check/) zusammen. Eine Vorlage braucht es noch nicht. Kommt ein passendes Programm, kann MANUEL die Bestätigung des Repair Café aus dem Ticket vorbereiten. Für das Repair Café selbst läuft der Antrag „GehT Weiter!“ im Bundesprogramm „Reparieren statt Wegwerfen“.

Im Antrag haben wir angekündigt, MANUEL später auch für Fragen wie »Wer verfügt über welche Kenntnisse?« und »Welche Werkzeuge und Maschinen stehen im Verein zur Verfügung?« einzusetzen.

- **Tags für Techniken.** Vorrang hat die Wissensdatenbank. Tickets werden nach drei Jahren gelöscht, Artikel bleiben und wachsen weiter, deshalb verlinkt MANUEL zuerst passende Artikel. Tags wie löten oder 3d-druck dienen danach vor allem als Ordnung für die Artikel. An Tickets bleiben sie optional, zum Beispiel um zu sehen, wie viele Tickets eines Termins Löten brauchen.
- **Weitere Dienste an Ollama, Entwurf in [ADR 45](docs/adr/0045-weitere-dienste-an-ollama-anbinden.adoc).** Nach dem Start am 05.12.2026, in dieser Reihenfolge:
  - [ ] Discourse ins Tailnet holen und dort den Port von Ollama freigeben, bis NetBird läuft, siehe [ADR 47](docs/adr/0047-dienste-zum-testen-im-tailnet-oeffnen.adoc)
  - [ ] In Discourse AI Ollama als Anbieter anlegen und die Adresse von MANUEL als erlaubte interne Adresse eintragen
  - [ ] Zusammenfassungen und ähnliche Themen testen, Embeddings für alle Beiträge nachts erzeugen
  - [ ] Workflow in n8n für Vikunja, der Vorschläge erst nach Freigabe schreibt
  - [ ] Discourse und Vikunja ins Verzeichnis von Verarbeitungstätigkeiten aufnehmen
- **Discourse als Wissensbasis und Chatbot.** Für das Forum gibt es im alten Repo die Rolle [discourse](https://github.com/makerspace-gt/docker-compose-server/tree/main/roles/discourse). Das mitgelieferte Plugin [discourse-ai](https://github.com/discourse/discourse/tree/main/plugins/discourse-ai) kann Ollama [direkt ansprechen](https://github.com/discourse/discourse/blob/main/plugins/discourse-ai/lib/completions/endpoints/ollama.rb). Es bringt einen KI-Bot mit eigenen Rollen und hinterlegten Dokumenten, Zusammenfassungen, semantische Suche und ähnliche Themen per Embedding mit. Ein Bot im Forum könnte Fragen zu Kenntnissen der Mitglieder und zu Werkzeugen beantworten, gestützt auf Beiträge und Dokumente des Vereins.
- **Open Notebook als Notizbuch für Quellen.** [Open Notebook](https://www.open-notebook.ai/) ist eine quelloffene Alternative zu NotebookLM von Google unter MIT-Lizenz, selbst gehostet mit Docker und SurrealDB. Es nimmt PDFs, Webseiten, Videos und Audio als Quellen auf, beantwortet Fragen dazu mit Belegen, durchsucht sie per Volltext und Vektoren und erzeugt Zusammenfassungen und Podcasts. Laut [README](https://github.com/lfnovo/open-notebook) nutzt es Ollama für Chat und Embeddings, also ginge es mit `qwen3.6:35b-a3b` und `bge-m3` auf MANUEL, ohne dass Daten das Haus verlassen. Denkbar sind zwei Einsätze. Die Literatur der Fallstudie aus der Zotero-Gruppe befragen und zusammenfassen, und Dokumente des Vereins wie Handbücher, Anleitungen und Protokolle für Fragen nach Werkzeugen und Kenntnissen bereitstellen. Es kennt bisher nur einen Benutzer mit optionalem Passwort und eine REST-API, mehrere Benutzer sind erst angedacht. Auf MANUEL hörte es wie die anderen Testdienste nur im Tailnet nach [ADR 47](docs/adr/0047-dienste-zum-testen-im-tailnet-oeffnen.adoc), mit Passwort. Speicherbedarf und die Qualität auf Deutsch sind noch nicht geprüft. Gelesen am 21.11.2026, Webseite und README
- **Schwierige Fälle an große Modelle.** Kommt das lokale Modell nicht weiter, könnte ein großes Modell in der Cloud helfen, etwa über [OpenRouter](https://openrouter.ai/). Nach [ADR 48](docs/adr/0048-keine-personenbezogenen-daten-nach-aussen-geben.adoc) ginge dafür nur ein Ausschnitt ohne Personenbezug hinaus. Entschieden ist das nicht.
- **Kommentare zur Fallstudie ohne Konto.** Ein selbst gehostetes Kommentarsystem wie Isso mit Freigabe durch das Team, Vorlage in [docs/recherche/kommentarsystem.md](docs/recherche/kommentarsystem.md).
- **Fotos zum Ticket.** Für die Erprobung Fotos mit Ticketnummer per Signal schicken und von n8n anhängen lassen, später Alben in Immich. Profilbilder, Status und Sticker lassen sich in signal-cli-rest-api abschalten, siehe [docs/recherche/fotos-zu-tickets.md](docs/recherche/fotos-zu-tickets.md).
- **Inventar.** Werkzeug, Verbrauchsmaterial und Ersatzteile mit Kosten erfassen, Kandidaten in [docs/recherche/inventar.md](docs/recherche/inventar.md). Die Entscheidung gehört in it-infrastructure.
- **Übersetzung mit LibreTranslate.** Kleine Modelle ordnen englischen Text besser ein, die Übersetzung durch das Sprachmodell machte aber Fehler, siehe [Einordnung](docs/einordnung.md). [LibreTranslate](https://github.com/LibreTranslate/LibreTranslate) läuft selbst gehostet, kann Deutsch nach Englisch und soll ohnehin in die IT des Vereins. Ein Vergleich an den Tickets steht aus.
- **Katalog als Karte.** Die Einträge mit `bge-m3` einbetten und als Karte zeigen, wie nah Gegenstände beieinander liegen. Die Achsen einer solchen Karte haben selbst keine Bedeutung. Achsen mit Bedeutung entstehen, wenn man jeden Eintrag auf Gegensatzpaare abbildet, etwa erzeugt Wärme gegen bewegt etwas, elektronisch gegen mechanisch oder tragbar gegen fest eingebaut.
- **Beiträge automatisch posten.** n8n könnte die Texte aus Sharecard und Ankündigung nach Freigabe durch einen Menschen auf Mastodon und Instagram posten, siehe [ADR 66](docs/adr/0066-pressemitteilung-und-beitraege-aus-vorlagen.adoc).
- **Wie weit kommt ein PC mit 32 GB?** Viele Repair Cafés hätten eher einen günstigeren PC mit 32 GB statt 64 GB. MANUEL lässt sich dafür ohne Umbau einschränken, mit dem Kernel-Parameter `mem=32G` und weniger UMA im BIOS als in [ADR 24](docs/adr/0024-16-gib-uma-fuer-die-gpu-reservieren.adoc), etwa 8 GiB. Gemessen würden dieselben Benchmarks und der Probelauf aus [ADR 70](docs/adr/0070-aufwertung-des-datensatzes-je-modell-messen.adoc), dazu ob Sprachmodell, `d3:9b` und `bge-m3` neben Zammad zusammen geladen bleiben. Das braucht zwei Neustarts und wäre eine eigene ADR. Die eingebauten 64 GB stecken als 2x 32 GB, ein Ausbau nach oben ginge nur durch Tausch beider Riegel.
- **Selbst antworten.** Ist MANUEL in einem Bereich nachweislich sehr sicher, könnte es dort Gästen selbst antworten. Bis dahin schreibt es nur Entwürfe, siehe [ADR 17](docs/adr/0017-einen-menschen-entscheiden-lassen.adoc).
- **Signal als Kanal für Benachrichtigungen.** Für [signal-cli-rest-api](https://github.com/bbernhard/signal-cli-rest-api) auf Basis von [signal-cli](https://github.com/AsamK/signal-cli) gibt es im alten Repo die Rolle [signal-cli-rest-api](https://github.com/makerspace-gt/docker-compose-server/tree/main/roles/signal-cli-rest-api). n8n könnte darüber Engagierte an Termine erinnern oder über neue Anmeldungen informieren. Später wäre auch ein Signal-Bot denkbar, der Fragen an MANUEL weiterleitet. Gäste schreiben wir nur mit ihrer Einwilligung an.

Beide Dienste würden denselben Ollama-Server über NetBird nutzen. Weitere Dienste wie Vikunja und LanguageTool beschreibt der [Plan für den Neuaufbau der IT](https://github.com/makerspace-gt/it-infrastructure/blob/main/PLAN.md).

## Zeitplan

Stand der Planung mit fünf Engagierten am 09.11.2026. Der Echtbetrieb und damit die Erprobung beginnen am 05.12.2026. Die Termine stammen aus der Statistik-Tabelle.

Tatsächlich ist MANUEL erst seit dem 17.12.2026 mit dem echten Zammad verbunden. Die Erprobung zählt deshalb ab dem 19.12.2026 mit vier Terminen, der 05.12. lief noch ohne MANUEL. Entschieden am 23.12.2026, siehe [ADR 32](docs/adr/0032-kennzahlen-der-erprobung-erheben.adoc).

| Datum | Ziel |
|---|---|
| bis 21.11.2026 | Helpdesk-VM mit Zammad und NetBird aus Stufe 1 des IT-Plans steht, die Version von Zammad ist geprüft. Stand 21.11.: in Arbeit |
| 21.11.2026 | Repair Café, Vorschläge in Open WebUI unter http://manuel:3000 im Tailnet zeigen, mit anonymisierten Tickets |
| bis 28.11.2026 | Felder in Zammad, Entscheidung über den Umstieg nach dem Vorabtest, Datenschutzhinweis, Löschfristen und SSD-Verschlüsselung |
| 05.12.2026 | geplanter Start des Echtbetriebs und der Erprobung, lief noch ohne MANUEL |
| 19.12.2026 | erster Termin mit MANUEL und Start der Erprobung |
| 31.12.2026 | Ende des Projektzeitraums, alle Ausgaben sind bezahlt |
| 16.01.2027 | zweiter Termin mit MANUEL, danach Entscheidung über den Umstieg auf n8n nach [ADR 40](docs/adr/0040-mit-dem-ticket-categorizer-von-zammad-beginnen.adoc) |
| 06.02. und 20.02.2027 | weitere Termine der Erprobung, der 02.01. fällt in die Winterpause |
| Januar bis März 2027 | n8n nach Stufe 2 des IT-Plans, Phase 5 und 6 |
| bis 31.03.2027 | Auswertung der Kennzahlen und Verwendungsnachweis |

Die Zwischenziele bis zum 28.11. folgen aus dem kritischen Weg. Alles in Zammad hängt an der neuen Helpdesk-VM, danach kommen Felder und Categorizer und erst dann der Echtbetrieb. Die Zuständigen stimmen die Zwischenziele ab.

### Pflicht und Kür

- **Pflicht bis 31.03.2027** ist die Erprobung im Echtbetrieb mit den vier Kennzahlen aus dem Antrag, dazu der Verwendungsnachweis mit Belegen der Veröffentlichung.
- **Kür** sind die Nachmeldung an Restarters, die Fallstudie in Version 1.0, die Sharecard, das Foto vom Typenschild, die Suche nach Anleitungen, die Wissensdatenbank, der Newsletter und die Terminvorschläge.
- Die Tickets von 2024 werden ab 2027 gelöscht. Soll die Nachmeldung sie noch erfassen, muss sie vorher laufen, auch wenn sie Kür ist.

### Rollen

Je Rolle eine Person und eine Vertretung. Die Namen trägt das Team ein.

| Rolle | Person | Vertretung |
|---|---|---|
| Betrieb von Mini-PC und IT | | |
| Einrichtung von Zammad | | |
| Ablauf am Empfang und Statistik-Tabelle | | |
| Klärung der Nachmeldung und englische Namen im Katalog | | |
| Gegenlesen der Fallstudie und Auswertung der Erprobung | | |

## Repo-Struktur

```
MANUEL/
├── README.md        Überblick und Förderhinweis
├── PLAN.md          dieser Plan
├── LICENSE          CC0 1.0
├── LICENSES/        Apache 2.0 für die Dateien aus dem image-template
├── Containerfile    eigenes uCore-Image, gebaut von .github/workflows/build.yml
├── Justfile         Befehle für den Build und für Prüfungen
├── build_files/     Skript für Pakete und Dienste im Image
├── system_files/    Dateien, die ins Image kopiert werden
├── butane/          Butane-Datei für die Installation und den Wechsel auf das Image
├── disk_config/     Einstellungen für Disk-Images aus dem image-template
├── docs/            Einrichtung, Betrieb, ADRs, Auswertungen, Grafiken und Recherchen
├── case-study/      Fallstudie in AsciiDoc, literatur.bib aus der Zotero-Gruppe
├── katalog/         Katalog der Gegenstände, CC BY-SA 4.0
├── category_check/  Dienst, der die Art des Geräts mit d3:9b prüft
├── eval/            Skripte in Python und R für Tests und Auswertungen, ohne echte Ticketdaten
├── zammad/          Einrichtung von Zammad als Ruby-Dateien mit compose.yml
├── testumgebung/    Testinstanz von Zammad mit Mailpit und n8n auf MANUEL
├── sharecard/       Resümee eines Termins als Bild
├── hermes/          Versuch mit dem Agenten Hermes vom 09.11.2026
├── quellen/         Quellen nach ADR 28, darunter Submodule wie zammad, restarters.net und ords-extra
├── compose.yaml     Beispiel-Stack für Nachnutzende, entsteht noch
├── prompts/         Kopien der Agenten-Konfiguration aus Zammad und Prompts für n8n, entsteht noch
├── n8n-workflows/   exportierte n8n-Workflows, entsteht noch
├── repair-cafe/     Submodul mit dem Repo des Teams, etwa für die Statistik
├── mapped-repair-events/  Submodul mit der Plattform der anstiftung, GPL-3.0
├── datenpotenzialanalyse-repairc-cafe-gt/  Submodul mit der Hausarbeit zu unseren Laufzetteln, CC BY 4.0
├── it-infrastructure/      Submodul mit der IT-Infrastruktur des Vereins als Code
└── ollama/                Submodul mit dem Quellcode von Ollama, MIT
```

Das Submodul von Ollama ist groß und deshalb in `.gitmodules` als shallow markiert. Quellen zu Zammad, zu den Daten der Open Repair Alliance, zu Restarters und zu ords-extra liegen unter `quellen/`, siehe [quellen/README.md](quellen/README.md). Die Quellen der übrigen Dienste liegen in it-infrastructure unter `upstream/`. Unsere eigenen exportierten Workflows liegen in `n8n-workflows/`, getrennt vom Submodul `upstream/n8n` in it-infrastructure.

Geheimnisse wie API-Token gehören nicht hierher. Sie liegen verschlüsselt im Ansible Vault von it-infrastructure.
