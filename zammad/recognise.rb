# Runs the AI agents of MANUEL for tickets whose device type or problem as reported is empty, without
# notifications to agents, see docs/adr/0075-geraet-und-defekt-auf-klick-erkennen.adoc. The agents fill only empty
# fields, the catalog suggestions follow as with the macro. Without APPLY=1 it only counts. Run with rails runner:
#   ssh root@HOST 'docker exec -i -e DAY=2026-12-19 zammad-railsserver bundle exec rails runner -' < zammad/recognise.rb
#
# DAY=2026-12-19 takes the repairs of that day, the rules for the title follow as with the macro.
# ALL=1 takes all tickets in Repairs and Repairs::Requests, newest first, also closed ones. Triggers stay off, so
# old titles stay, and updated_at gets its old value plus one second, so lists and jobs barely notice. LIMIT=10 for a probe,
# UNTIL=2026-12-19T07:00 starts no ticket after that time. It can stop and run again, filled tickets drop out.

UserInfo.current_user_id = 1
EXCLUDED_TAGS = %w[spam no-info delete obsolete EUReCA].freeze
zone = Setting.get('timezone_default').presence || 'Europe/Berlin'
empty = "coalesce(device_type, '') = '' or coalesce(problem_reported, '') = ''"
all = ENV['ALL'] == '1'

if all
  ids = Ticket.joins(:group).where(groups: { name: ['Repairs', 'Repairs::Requests'] }).where(empty).order(id: :desc).pluck(:id)
  excluded = Tag.joins(:tag_item, :tag_object).where(tag_objects: { name: 'Ticket' }, tag_items: { name: EXCLUDED_TAGS })
                .distinct.pluck(:o_id)
  ids -= excluded
  label = 'Alle'
else
  day = Date.parse(ENV.fetch('DAY'))
  ids = Ticket.joins(:group).where(groups: { name: 'Repairs' }).where(pending_time: day.in_time_zone(zone).all_day)
              .where(empty).order(:id).pluck(:id)
  label = day.to_s
end
ids = ids.first(Integer(ENV['LIMIT'])) if ENV['LIMIT'].present?
stop_at = ENV['UNTIL'].present? ? ActiveSupport::TimeZone[zone].parse(ENV['UNTIL']) : nil
# Without the agents that may overwrite, they run only with zammad/review.rb, see ADR 89
agents = AI::Agent.where(active: true).where('name like ?', 'MANUEL: %').where.not('name like ?', 'MANUEL: Review %')
                  .order(:id).to_a
puts "#{label}: #{ids.size} Tickets ohne Art oder Defekt, Agenten #{agents.map(&:name).join(', ')}"
if ENV['APPLY'] != '1'
  puts 'Probelauf, mit -e APPLY=1 laufen die Agenten'
  exit
end

# The agents commit on their own with disable_notification only, the request options reach every commit
TransactionDispatcher.request_options = -> { { disable_notification: true, disable: ['Transaction::Trigger'] } } if all
notifications = OnlineNotification.count
customer = Ticket::Article::Sender.find_by(name: 'Customer')
done = errors = 0
ids.each do |id|
  if stop_at && Time.current >= stop_at
    puts "Halt um #{Time.current.in_time_zone(zone).strftime('%H:%M')}, #{ids.size - done} Tickets offen"
    break
  end
  ticket = Ticket.find(id)
  updated_at = ticket.updated_at
  articles = ticket.articles.where(internal: false).order(:id)
  article = all ? (articles.find_by(sender: customer) || articles.first) : articles.last
  agents.each do |agent|
    UserInfo.current_user_id = 1
    Transaction.execute(disable_notification: true) do
      Service::AI::Agent::Run.execute(ai_agent: agent, ticket: Ticket.find(id), article: article || ticket.articles.last)
    end
  rescue => e
    errors += 1
    puts "Ticket #{id}, #{agent.name}: #{e.class}"
  end
  if all
    # one second later, because the browser takes a ticket only when updated_at grew
    Ticket.where(id: id).update_all(updated_at: updated_at + 1.second) # rubocop:disable Rails/SkipsModelValidations
    Ticket.find(id).search_index_update_backend if SearchIndexBackend.enabled?
  end
  done += 1
  puts "#{Time.current.in_time_zone(zone).strftime('%H:%M')} #{done} von #{ids.size}, Fehler #{errors}" if (done % 10).zero?
end
filled = Ticket.where(id: ids.first(done)).where.not(device_type: [nil, '']).count
reported = Ticket.where(id: ids.first(done)).where.not(problem_reported: [nil, '']).count
puts "Bearbeitet #{done}, mit Art #{filled}, mit Defekt #{reported}, Fehler #{errors}, " \
     "neue Benachrichtigungen #{OnlineNotification.count - notifications}"
