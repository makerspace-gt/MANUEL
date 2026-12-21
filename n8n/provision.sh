#!/bin/bash
# Hands the API token of the Zammad agent n8n to n8n and imports the workflows of n8n/workflows, see
# n8n/README.md. Runs from this repository against the server with both containers:
#   n8n/provision.sh root@unseven.makerspace-gt.de
# The token is created in the Zammad container and piped into the n8n container, it never reaches this
# computer or a terminal. Can run again, the token is kept and the workflows are replaced.
set -euo pipefail

host=${1:?Aufruf: n8n/provision.sh root@server}
zammad=${ZAMMAD_CONTAINER:-zammad-railsserver}
n8n=${N8N_CONTAINER:-n8n}
dir=$(cd "$(dirname "$0")" && pwd)

for file in "$dir"/workflows/*.json; do
  ssh "$host" "docker exec -i $n8n sh -c 'cat > /tmp/workflow-$(basename "$file")'" < "$file"
done

ssh "$host" bash -s -- "$zammad" "$n8n" <<'REMOTE'
set -euo pipefail
zammad=$1 n8n=$2

# The user n8n comes from zammad/n8n.rb, a token of its own with the rights of an agent, an existing one is kept
read -r -d '' ruby <<'RUBY' || true
user = User.find_by!(login: 'n8n')
token = Token.find_by(user: user, action: 'api', name: 'n8n') ||
        Token.create!(user: user, action: 'api', persistent: true, name: 'n8n',
                      preferences: { permission: ['ticket.agent'] })
puts "MANUEL_TOKEN=#{token.token}"
RUBY

# Writes the credential for n8n readable only by n8n, the token arrives on stdin
read -r -d '' javascript <<'JAVASCRIPT' || true
let token = '';
process.stdin.on('data', chunk => token += chunk).on('end', () => {
  token = token.trim();
  if (!token) { console.error('Kein Token, gibt es den Benutzer n8n in Zammad?'); process.exit(1); }
  const credentials = [{ id: 'manuelZammadApi0', name: 'Zammad API', type: 'httpHeaderAuth',
                         data: { name: 'Authorization', value: `Token token=${token}` } }];
  require('fs').writeFileSync('/tmp/manuel-credentials.json', JSON.stringify(credentials), { mode: 0o600 });
});
JAVASCRIPT

printf '%s\n' "$ruby" \
  | docker exec -i "$zammad" bundle exec rails runner - 2>/dev/null \
  | sed -n 's/^MANUEL_TOKEN=//p' \
  | docker exec -i "$n8n" node -e "$javascript"

status=0
docker exec "$n8n" n8n import:credentials --input=/tmp/manuel-credentials.json >/dev/null 2>&1 || status=$?
docker exec "$n8n" rm -f /tmp/manuel-credentials.json
[ "$status" -eq 0 ] || { echo "Zugangsdaten nicht importiert"; exit "$status"; }
echo "Zugangsdaten Zammad API übergeben"

for file in $(docker exec "$n8n" sh -c 'ls /tmp/workflow-*.json'); do
  id=$(docker exec "$n8n" node -e "console.log(require('$file').id)")
  docker exec "$n8n" n8n import:workflow --input="$file" 2>&1 | tail -n1
  docker exec "$n8n" n8n publish:workflow --id="$id" 2>&1 | tail -n1
  docker exec "$n8n" rm -f "$file"
done

# Published workflows start with the next start of n8n
docker restart "$n8n" >/dev/null
echo "n8n neu gestartet"
REMOTE
