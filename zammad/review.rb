# Runs the agents of MANUEL that may overwrite and empty fields on a set of tickets, see
# docs/adr/0089-felder-mit-einem-zweiten-agenten-berichtigen.adoc. Without APPLY=1 it only asks and lists what would
# change, zammad/agent_guard.rb decides as in the macro. Triggers, time based triggers and notifications stay off, and
# the title must not change. Run with rails runner:
#   ssh root@HOST 'docker exec -i -e TAG=2024-01-06 zammad-railsserver bundle exec rails runner -' < zammad/review.rb
#
# TAG=2024-01-06 takes the devices of that Repair Café as in ADR 86, the tickets in Repairs with the tag whose last date
# tag it is, without No-show. IDS="171406 171517" takes these ticket ids instead. AGENTS=fields,problem chooses the
# agents, default fields. The answers go to /tmp/review_answers.tsv.

AGENT_NAMES = { 'fields' => 'MANUEL: Review fields', 'problem' => 'MANUEL: Review problem' }.freeze
DATE_TAG = %r{\A\d{4}-\d{2}-\d{2}\z}
OFF = { disable: %w[Transaction::Trigger Transaction::TimeBasedTrigger Transaction::Notification],
        disable_notification: true }.freeze

UserInfo.current_user_id = 1
apply = ENV['APPLY'] == '1'
agents = ENV.fetch('AGENTS', 'fields').split(',').map { |key| AI::Agent.find_by!(name: AGENT_NAMES.fetch(key.strip)) }

if ENV['IDS'].present?
  ids = ENV['IDS'].split.map(&:to_i)
else
  tag = ENV.fetch('TAG')
  ids = Ticket.joins(:group).where(groups: { name: 'Repairs' }).order(:id).select do |ticket|
    tags = ticket.tag_list
    tags.include?(tag) && tags.grep(DATE_TAG).max == tag && !ticket[:repair_result].to_s.start_with?('No-show')
  end.map(&:id)
end
puts "#{ids.size} Tickets, Agenten #{agents.map(&:name).join(', ')}, #{apply ? 'mit Schreiben' : 'nur fragen'}"

TransactionDispatcher.request_options = -> { OFF }
clean = ->(value) { value.to_s.gsub(%r{[\t\r\n]+}, ' ') }
rows = [%w[id number agent field before after written].join("\t")]
save = -> { File.write('/tmp/review_answers.tsv', "#{rows.join("\n")}\n") }

ids.each do |id|
  ticket = Ticket.find(id)
  title = ticket.title
  notes = agents.map do |agent|
    short = agent.name.delete_prefix('MANUEL: ')
    run = Service::AI::Agent::Run.new(ai_agent: agent, ticket: ticket)
    attempts = 0
    begin
      attempts += 1
      raw = run.send(:fetch_ai_agent_result)
      template = Service::AI::Agent::Run::Perform::Agent.new(ai_agent: agent, ai_result: raw) # rubocop:disable Zammad/ForbidCallingServiceDirectly
      raise Service::AI::Agent::Run::TemporaryError, 'structure' if !template.result_structure_matches_content?
    # also when the model put text around the JSON, the next answer is usually clean
    rescue Service::AI::Agent::Run::TemporaryError, Service::AI::Agent::Run::PermanentError => e
      retry if attempts < 3
      next "#{short} Fehler #{e.message}"
    rescue => e
      next "#{short} Fehler #{e.class} #{e.message}"
    end

    ticket.reload
    changes = template.perform.deep_dup
    run.send(:manuel_review_changes!, changes)
    fields = changes.keys.filter_map { |key| key[ManuelAgentGuard::FIELD, 1] }
    before = fields.index_with { |field| ticket[field] }
    run.send(:apply_perform_changes, template) if apply && fields.any?
    ticket.reload
    fields.each do |field|
      after = changes["ticket.#{field}"]['value']
      written = apply && ticket[field].to_s == after.to_s
      rows << [ticket.id, ticket.number, short, field, clean.(before[field]), after == '' ? '(leer)' : clean.(after),
               written ? 'ja' : ''].join("\t")
    end
    "#{short} #{fields.any? ? fields.map { |field| "#{field}=#{changes["ticket.#{field}"]['value'].inspect}" }.join(', ') : 'nichts'}"
  end
  puts "#{ticket.number} #{title.inspect} | #{notes.join('; ')}"
  next if ticket.reload.title == title

  Transaction.execute(OFF) { ticket.update!(title: title, updated_by_id: 1) }
  save.()
  abort "Titel von #{ticket.number} hatte sich geändert und wurde zurückgesetzt, Lauf angehalten"
end

save.()
puts "Antworten: #{rows.size - 1} Änderungen in /tmp/review_answers.tsv"
