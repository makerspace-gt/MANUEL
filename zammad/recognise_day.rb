# Runs the AI agents of MANUEL for the repairs of one day whose device type or problem as reported is empty,
# without notifications to agents, see docs/adr/0075-geraet-und-defekt-auf-klick-erkennen.adoc. The agents fill
# only empty fields, the rules for title and catalog suggestions follow as with the macro.
# DAY=2026-12-19 picks the day of the appointments, without APPLY=1 it only counts. Run with rails runner:
#   ssh root@HOST 'docker exec -i -e DAY=2026-12-19 zammad-railsserver bundle exec rails runner -' < zammad/recognise_day.rb

UserInfo.current_user_id = 1
day = Date.parse(ENV.fetch('DAY'))
ids = Ticket.joins(:group).where(groups: { name: 'Repairs' })
            .where(pending_time: day.in_time_zone(Setting.get('timezone_default').presence || 'Europe/Berlin').all_day)
            .where("coalesce(device_type, '') = '' or coalesce(problem_reported, '') = ''").order(:id).pluck(:id)
agents = AI::Agent.where(active: true).where('name like ?', 'MANUEL: %').order(:id).to_a
puts "#{day}: #{ids.size} Tickets ohne Art oder Defekt, Agenten #{agents.map(&:name).join(', ')}"
if ENV['APPLY'] != '1'
  puts 'Probelauf, mit -e APPLY=1 laufen die Agenten'
  exit
end

notifications = OnlineNotification.count
ids.each do |id|
  agents.each do |agent|
    UserInfo.current_user_id = 1
    ticket = Ticket.find(id)
    Transaction.execute(disable_notification: true) do
      Service::AI::Agent::Run.execute(ai_agent: agent, ticket: ticket, article: ticket.articles.where(internal: false).last || ticket.articles.last)
    end
  rescue => e
    puts "Ticket #{id}, #{agent.name}: #{e.class}"
  end
end
filled = Ticket.where(id: ids).where.not(device_type: [nil, '']).count
puts "Mit Art danach: #{filled} von #{ids.size}, neue Benachrichtigungen: #{OnlineNotification.count - notifications}"
