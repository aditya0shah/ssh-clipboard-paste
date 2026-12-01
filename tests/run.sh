#!/bin/bash
# Hermetic test: stubs replace osascript and ssh, and the "remote" is a temporary home directory.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/remote" "$tmp/local" "$tmp/mac"

# osascript stub: writes the files listed in $CLIPBOARD_FILES as the clipboard manifest.
cat > "$tmp/bin/osascript" <<'STUB'
#!/bin/bash
[[ "${1:-}" == -l ]] || exit 0
cat >/dev/null
printf '%s' "${CLIPBOARD_FILES:-}" > "$4"
STUB
# ssh stub: host "down" fails, any other host runs the command in the fake remote home.
cat > "$tmp/bin/ssh" <<'STUB'
#!/bin/bash
host=${@: -2:1}
[[ "$host" == down ]] && exit 255
HOME="$REMOTE_HOME" bash -c "${@: -1}"
STUB
chmod +x "$tmp/bin/"*
sed -e "s#/usr/bin/osascript#$tmp/bin/osascript#g" -e "s#/usr/bin/ssh #$tmp/bin/ssh #g" \
  "$here/ssh-clipboard-paste" > "$tmp/paste"
export HOME="$tmp/mac" REMOTE_HOME="$tmp/remote"

printf 'one' > "$tmp/local/a b.txt"
printf 'two' > "$tmp/local/c.png"
out=$(CLIPBOARD_FILES="$tmp/local/a b.txt"$'\n'"$tmp/local/c.png"$'\n' bash "$tmp/paste" down up)
paths=${out#$'\e[200~'}
paths=${paths%$'\e[201~'}
read -r -a got <<< "$paths"
[[ ${#got[@]} == 2 ]] || { echo "expected 2 paths, got: $paths"; exit 1; }
[[ "${got[0]}" == "$tmp/remote/.cache/ssh-paste/"*-1-a_b.txt && "$(cat "${got[0]}")" == one ]] || { echo "bad first upload"; exit 1; }
[[ "${got[1]}" == *-2-c.png && "$(cat "${got[1]}")" == two ]] || { echo "bad second upload"; exit 1; }
[[ "$out" == $'\e[200~'* && "$out" == *$'\e[201~' && "$out" != *$'\n'* ]] || { echo "paste must be bracketed with no newline"; exit 1; }
[[ -z $(find "$tmp/remote" -name '*.part') ]] || { echo "left a partial file"; exit 1; }

if SSH_PASTE_DIR=../escape CLIPBOARD_FILES="$tmp/local/c.png"$'\n' bash "$tmp/paste" up >/dev/null; then
  echo "accepted a directory outside the remote home"; exit 1
fi
if out=$(CLIPBOARD_FILES="$tmp/local/c.png"$'\n' bash "$tmp/paste" down); then
  echo "reported success with every host down"; exit 1
fi
[[ -z "$out" ]] || { echo "typed text after a failed upload"; exit 1; }
SSH_PASTE_DIR=uploads/today CLIPBOARD_FILES="$tmp/local/c.png"$'\n' bash "$tmp/paste" up >/dev/null
[[ -n $(find "$tmp/remote/uploads/today" -name '*-1-c.png') ]] || { echo "SSH_PASTE_DIR ignored"; exit 1; }
echo "all tests passed"
