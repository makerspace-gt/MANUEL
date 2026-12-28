# Fills the repair fields of open tickets in the repair groups with empty values where they have none yet.
# The browser saves empty values on the first save of a ticket, and the history then lists every field as
# changed from empty to empty. Written straight to the database, so there is no history, no notification,
# no trigger and updated_at stays, see docs/adr/0075-geraet-und-defekt-auf-klick-erkennen.adoc.
# Zammad treats only a missing value as "not set" (lib/selector/sql.rb), no rule of MANUEL checks these fields so.
# Without APPLY=1 it only counts. Run with rails runner:
#   ssh root@HOST 'docker exec -i zammad-railsserver bundle exec rails runner -' < zammad/empty_fields.rb

FIELDS = %w[device_type brand device_model product_age_qualifier power_supply problem_reported problem problem_found solution
            repair_result safety_test needs].freeze
LISTS = %w[hazards].freeze

groups = Group.where('name = ? or name like ?', 'Repairs', 'Repairs::%').pluck(:id)
open = Ticket::State.where.not(name: %w[closed merged removed]).pluck(:id)
columns = (FIELDS + LISTS).select { |field| Ticket.column_names.include?(field) }
tickets = Ticket.where(group_id: groups, state_id: open).where(columns.map { |field| "#{field} IS NULL" }.join(' OR '))
puts "Offene Tickets in #{Group.where(id: groups).pluck(:name).join(', ')} mit Feldern ohne Wert: #{tickets.count}"
if ENV['APPLY'] != '1'
  puts 'Probelauf, mit -e APPLY=1 werden leere Werte eingetragen'
  exit
end

count = 0
tickets.find_each do |ticket|
  values = columns.select { |field| ticket[field].nil? }.to_h { |field| [field, LISTS.include?(field) ? [] : ''] }
  ticket.update_columns(values) # rubocop:disable Rails/SkipsModelValidations
  count += 1
end
puts "Leere Werte eingetragen in #{count} Tickets"
