# Switches off the older rules that code in zammad/ replaces, moves the statistics tickets of earlier dates
# and renames tags, for a Zammad that was used before MANUEL, see
# docs/adr/0058-felder-des-bestehenden-zammad-uebernehmen.adoc and
# docs/adr/0062-datums-tags-und-monatsuebersichten-automatisch-pflegen.adoc. Runs after
# zammad/migrate_fields.rb, right before the new rules are added:
#   rails runner zammad/migrate_rules.rb           shows what would change
#   MANUEL_MIGRATE=apply rails runner zammad/migrate_rules.rb
#
# Nothing is deleted. Tickets are moved without callbacks, so no trigger fires. Can run again.

APPLY = ENV['MANUEL_MIGRATE'] == 'apply' unless defined?(APPLY)

# Rules of our Zammad that code in zammad/ replaces. They are switched off, not deleted.
REPLACED_RULES = {
  Macro => ['1. Tag Date', '2. Untag next-event'],
  # The cancellation of zammad/workflows.rb asks first, a proposal left open after the date becomes no-show
  Job   => ['Automatisch am Vortag schließen, wenn keinen Terminbestätigung erfolgt'],
}.freeze

replaced = []
REPLACED_RULES.each do |model, names|
  model.where(name: names, active: true).find_each do |record|
    replaced << "#{model.name} #{record.name}"
    record.update!(active: false) if APPLY
  end
end
puts "Ersetzte Regeln #{APPLY ? 'abgeschaltet' : 'würden abgeschaltet'}: #{replaced.join(', ').presence || 'keine'}"

# Statistics tickets of earlier dates move to Repairs::Events, without callbacks, so no trigger fires
events = Group.find_by(name: 'Repairs::Events')
statistics = Ticket.where(title: %w[Statistik Statistics], group_id: Group.where(name: 'Repairs').select(:id))
puts "Statistik-Tickets #{APPLY ? 'verschoben' : 'würden verschoben'}: #{statistics.count}#{events ? '' : ', Gruppe Repairs::Events fehlt'}"
statistics.update_all(group_id: events.id) if APPLY && events # rubocop:disable Rails/SkipsModelValidations

# Tags are English like all names in Zammad. Tag::Item.rename also changes overviews, triggers, jobs and
# postmaster filters, macros it leaves out. When the new tag exists already, rename merges and changes no
# rule, so both steps run here for every model.
RENAMED_TAGS = { 'abgelehnt' => 'obsolete' }.freeze

RENAMED_TAGS.each do |old_name, new_name|
  item = Tag::Item.find_by(name: old_name)
  rules = (Tag::Item.all_objects + Macro.all).select do |record|
    %i[condition perform].any? { |field| record.has_attribute?(field) && record[field].to_json.include?(%("#{old_name}")) }
  end
  puts "Tag #{old_name} #{APPLY ? 'heißt jetzt' : 'hieße'} #{new_name}, #{item ? Tag.where(tag_item_id: item.id).count : 0} Tickets, " \
       "Regeln #{rules.map(&:name).join(', ').presence || 'keine'}"
  next if !APPLY

  Tag::Item.rename(id: item.id, name: new_name) if item
  rules.each do |record|
    changed = %i[condition perform].map { |field| record.has_attribute?(field) && Tag::Item.update_tag_values(record[field], old_name, new_name) }.any?
    record.save! if changed
  end
end
