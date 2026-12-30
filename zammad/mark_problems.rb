# Puts the mark of zammad/agent_guard.rb (ManuelAgentGuard::MARKS) after findings that an AI agent wrote before the
# mark existed, see docs/adr/0093-ki-befunde-nach-ai-act-kennzeichnen.adoc. A finding counts as written by AI when the
# last change of the field in the history comes from an AI agent, from System or from user n8n, like in the node
# "skip tickets done since" of n8n/workflows/refine_tickets.json. Findings a person changed last stay as they are.
# Triggers, time based triggers and notifications stay off, the title does not change. Without APPLY=1 it only counts
# and lists the tickets in /tmp/mark_problems.tsv. Run with rails runner:
#   ssh root@HOST 'docker exec -i [-e APPLY=1] zammad-railsserver bundle exec rails runner -' < zammad/mark_problems.rb

OFF = { disable: %w[Transaction::Trigger Transaction::TimeBasedTrigger Transaction::Notification],
        disable_notification: true }.freeze

UserInfo.current_user_id = 1
apply = ENV['APPLY'] == '1'
machine = [1, User.find_by(login: 'n8n')&.id].compact
object = History::Object.find_by!(name: 'Ticket')
clean = ->(value) { value.to_s.gsub(%r{[\t\r\n]+}, ' ') }

ManuelAgentGuard::MARKS.each do |field, mark|
  attribute = History::Attribute.find_by(name: field)
  next puts("#{field}: noch keine Historie") if !attribute

  rows = [%w[id number by after].join("\t")]
  counts = Hash.new(0)
  Ticket.where.not(field => [nil, '']).find_each do |ticket|
    next counts['schon gekennzeichnet'] += 1 if ticket[field].include?(mark)

    last = History.where(history_object_id: object.id, o_id: ticket.id, history_attribute_id: attribute.id)
                  .order(:id).last
    next counts['ohne Historie'] += 1 if !last

    by_ai = last.sourceable_type == 'AI::Agent' || machine.include?(last.created_by_id)
    next counts['zuletzt von Menschen'] += 1 if !by_ai

    after = "#{ticket[field].strip} #{mark}"
    rows << [ticket.id, ticket.number, last.sourceable_name.presence || last.created_by_id, clean.(after)].join("\t")
    counts['zu kennzeichnen'] += 1
    next if !apply

    title = ticket.title
    Transaction.execute(OFF) { ticket.update!(field => after, updated_by_id: 1) }
    abort "Titel von #{ticket.number} hat sich geändert, Lauf angehalten" if ticket.reload.title != title
  end

  File.write("/tmp/mark_#{field}s.tsv", "#{rows.join("\n")}\n")
  puts "#{field}: #{counts.map { |key, count| "#{key} #{count}" }.join(', ')}, #{apply ? 'geschrieben' : 'nur gezählt'}"
end
