#!/usr/bin/env bash
# End-to-end test: server admins issue, list and revoke registration invites from their client
# Requires: dev/run.sh server running on an empty database (the first account becomes the server admin).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/e2e-lib.sh"

INV="$HS/_matrix/client/unstable/com.freechat/invites"
inv() { # inv TOKEN METHOD [PATH] [JSON] -> body
	curl -s -X "$2" "$INV${3:-}" -H "Authorization: Bearer $1" -H 'Content-Type: application/json' ${4:+-d "$4"}
}
inv_status() { # like inv -> HTTP status
	curl -s -o /dev/null -w '%{http_code}' -X "$2" "$INV${3:-}" -H "Authorization: Bearer $1" \
		-H 'Content-Type: application/json' ${4:+-d "$4"}
}
signup_status() { # signup_status NAME INVITE -> HTTP status of registering with that invite
	local session
	session=$(curl -s -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
		-d "{\"username\":\"$1\",\"password\":\"pw-$1\"}" | j 'd.get("session", "")')
	curl -s -o /dev/null -w '%{http_code}' -X POST "$HS/_matrix/client/v3/register" -H 'Content-Type: application/json' \
		-d "{\"username\":\"$1\",\"password\":\"pw-$1\",\"auth\":{\"type\":\"m.login.registration_token\",\"token\":\"$2\",\"session\":\"$session\"}}"
}

ADMIN=$(register "invadmin$SUFFIX"); USER=$(register "invuser$SUFFIX")

echo "Only server admins:"
check "the admin can list invites" "[[ \$(inv_status '$ADMIN' GET) == 200 ]]"
check "a regular user cannot list invites" "[[ \$(inv_status '$USER' GET) == 403 ]]"
check "a regular user cannot issue invites" "[[ \$(inv_status '$USER' POST '' '{\"max_uses\":1}') == 403 ]]"
check "an unknown access token is refused" "[[ \$(inv_status nonsense GET) == 401 ]]"
check "no access token is refused" "[[ \$(curl -s -o /dev/null -w '%{http_code}' '$INV') =~ ^4 ]]"

echo "Issuing:"
ONE=$(inv "$ADMIN" POST '' '{"max_uses":1,"max_age_secs":3600}')
CODE=$(echo "$ONE" | j 'd["token"]')
check "the answer has the code and its limits" "[[ -n '$CODE' && \$(echo '$ONE' | j 'd[\"max_uses\"] == 1 and d[\"uses\"] == 0 and d[\"expires_at\"] > 1.7e12') == True ]]"
check "an invite without any limit is refused" "[[ \$(inv_status '$ADMIN' POST '' '{}') == 400 ]]"
check "an invite for no accounts is refused" "[[ \$(inv_status '$ADMIN' POST '' '{\"max_uses\":0}') == 400 ]]"
check "the list has the code" "inv '$ADMIN' GET | grep -q '$CODE'"
check "the list leaves out the configured registration token" "! inv '$ADMIN' GET | grep -q '$TOKEN_REG'"
check "a regular user cannot revoke it" "[[ \$(inv_status '$USER' DELETE '/$CODE') == 403 ]]"

echo "Signing up:"
check "the code creates an account" "[[ \$(signup_status 'invited$SUFFIX' '$CODE') == 200 ]]"
check "it does not create a second one" "[[ \$(signup_status 'second$SUFFIX' '$CODE') != 200 ]]"
check "a used-up code leaves the list" "! inv '$ADMIN' GET | grep -q '$CODE'"

echo "Revoking:"
CODE2=$(inv "$ADMIN" POST '' '{"max_uses":5}' | j 'd["token"]')
check "the admin revokes a code" "[[ \$(inv_status '$ADMIN' DELETE '/$CODE2') == 200 ]]"
check "it creates no account any more" "[[ \$(signup_status 'third$SUFFIX' '$CODE2') != 200 ]]"
check "the configured registration token cannot be revoked" "[[ \$(inv_status '$ADMIN' DELETE '/$TOKEN_REG') == 403 ]]"

summary
