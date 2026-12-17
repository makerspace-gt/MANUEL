# Press triggers named "Pressemitteilung <medium>" get the name zammad/press.rb looks for, their recipient
# joins the organization Presse. active stays as it is, the next run of press.rb takes the text from
# zammad/texts/press_release.de.html, see docs/adr/0066-pressemitteilung-und-beitraege-aus-vorlagen.adoc.
# Runs after a first run of press.rb, because the organization must exist:
#   rails runner zammad/migrate_press.rb           shows what would change
#   MANUEL_MIGRATE=apply rails runner zammad/migrate_press.rb

APPLY = ENV['MANUEL_MIGRATE'] == 'apply' unless defined?(APPLY)

press = Organization.find_by(name: 'Presse')
renamed = Trigger.where('name LIKE ?', 'Pressemitteilung %').map do |trigger|
  medium = trigger.name.delete_prefix('Pressemitteilung ')
  users = User.where(id: Array(trigger.perform.dig('notification.email', 'recipient')).filter_map { |r| r[%r{\Auserid_(\d+)\z}, 1] })
  if APPLY
    trigger.update!(name: "Press release: #{medium}", updated_by_id: 1)
    users.each do |user|
      next if press.nil? || user.all_organization_ids.include?(press.id)

      user.organization_id.nil? ? user.update!(organization_id: press.id) : user.update!(organization_ids: user.organization_ids | [press.id])
    end
  end
  "#{medium} (#{users.size} Empfänger)"
end
puts "Pressemitteilungen #{APPLY ? 'übernommen' : 'würden übernommen'}: #{renamed.join(', ').presence || 'keine'}" \
     "#{press ? '' : ', Organisation Presse fehlt, erst zammad/setup.rb ausführen'}"
