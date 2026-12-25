#!/usr/bin/env bash
# new-cdserver.sh - sets up a Killing Floor 2 dedicated server on Linux, for CD Evolved or for
# plain KF2 ("vanilla"), and writes a start script and a systemd unit. The Linux counterpart of
# tools/New-CDServer.ps1.
#
#   ./new-cdserver.sh --dir ~/kf2server --install --workshop-id 3862165189 --name 'CD Evolved'
#   ./new-cdserver.sh --dir ~/kf2server --mode vanilla --instance 2 --name 'KF2 HoE' --difficulty 3
#
# Run it as the user the server runs as (not root); --systemd and --ufw need root or sudo.
# See --help, and docs/RELEASE.md for the whole procedure.
set -euo pipefail

usage() {
    cat <<'EOF'
Usage: new-cdserver.sh --dir DIR [options]

  --dir DIR                 the KF2 dedicated server folder (SteamCMD app 232130)
  --install                 install or update the server in DIR with SteamCMD first
                            (SteamCMD itself is downloaded to ~/steamcmd when missing)
  --mode cd|vanilla         cd (default): CD Evolved. vanilla: plain KF2 Survival, no mods
  --workshop-id ID          cd: use CD Evolved from the Workshop item ID (3862165189). The start
                            script fetches and updates it with SteamCMD (downloaded when missing)
  --local-package DIR       cd: copy a package folder (dist/package) instead, for testing
                            before the Workshop upload (players then need the same files)
  --instance N              1-20 (default 1). Each instance has its own config folder and
                            ports: game 7777+N-1, query 27015+N-1, WebAdmin 8080+N-1.
                            Give a CD server and a vanilla server different numbers.
  --name NAME               server name (default 'CD Evolved' or 'Killing Floor 2')
  --map MAP                 first map (default KF-BioticsLab)
  --difficulty 0-3          Normal, Hard, Suicidal, Hell on Earth (default 3)
  --length 0-2              short, medium, long (default 2)
  --players N               1-12 (default 6)
  --takeover on|off         let matchmaking take over the empty server with its own
                            difficulty and length (default off: the settings stay fixed)
  --admin-password-file F   use the password on the first line of F (default: a new random
                            one, saved in DIR/<Name>-<N>-admin.txt, readable only by you)
  --web-dir DIR             the welcome screen pictures to serve (default: Web next to this
                            script, or config/web of the repository)
  --systemd                 install the systemd units (needs root; without it the unit files
                            are only written to DIR and the commands to install them are shown):
                            the server, restarted when it stops, and a health check every
                            minute that restarts it when its WebAdmin stops answering (#50).
                            Put a Discord webhook URL in DIR/<Name>-<N>-webhook.txt to get a
                            notice when the server crashes or hangs.
  --ufw                     open the ports with ufw (needs root)
  --init-timeout SECONDS    how long to wait for the first start to write the config (180)
EOF
}

die() { echo "error: $*" >&2; exit 1; }

DIR=""; MODE="cd"; WORKSHOP_ID=""; LOCAL_PACKAGE=""; INSTANCE=1; NAME=""
MAP="KF-BioticsLab"; DIFFICULTY=3; LENGTH=2; PLAYERS=6; TAKEOVER="off"; PWFILE=""
WEB_DIR=""; INSTALL=0; SYSTEMD=0; UFW=0; INIT_TIMEOUT=180

while [ $# -gt 0 ]; do
    case "$1" in
        --dir) DIR="${2:?}"; shift 2 ;;
        --install) INSTALL=1; shift ;;
        --mode) MODE="${2:?}"; shift 2 ;;
        --workshop-id) WORKSHOP_ID="${2:?}"; shift 2 ;;
        --local-package) LOCAL_PACKAGE="${2:?}"; shift 2 ;;
        --instance) INSTANCE="${2:?}"; shift 2 ;;
        --name) NAME="${2:?}"; shift 2 ;;
        --map) MAP="${2:?}"; shift 2 ;;
        --difficulty) DIFFICULTY="${2:?}"; shift 2 ;;
        --length) LENGTH="${2:?}"; shift 2 ;;
        --players) PLAYERS="${2:?}"; shift 2 ;;
        --takeover) TAKEOVER="${2:?}"; shift 2 ;;
        --admin-password-file) PWFILE="${2:?}"; shift 2 ;;
        --web-dir) WEB_DIR="${2:?}"; shift 2 ;;
        --systemd) SYSTEMD=1; shift ;;
        --ufw) UFW=1; shift ;;
        --init-timeout) INIT_TIMEOUT="${2:?}"; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; die "unknown option $1" ;;
    esac
done

# --- checks -------------------------------------------------------------------------------
[ -n "$DIR" ] || { usage >&2; die "--dir is required"; }
case "$MODE" in cd|vanilla) ;; *) die "--mode must be cd or vanilla" ;; esac
in_range() { [[ "$1" =~ ^[0-9]+$ ]] && [ "$1" -ge "$2" ] && [ "$1" -le "$3" ]; }
in_range "$INSTANCE" 1 20 || die "--instance must be 1-20"
in_range "$DIFFICULTY" 0 3 || die "--difficulty must be 0-3"
in_range "$LENGTH" 0 2 || die "--length must be 0-2"
in_range "$PLAYERS" 1 12 || die "--players must be 1-12"
case "$TAKEOVER" in on|off) ;; *) die "--takeover must be on or off" ;; esac
[[ "$MAP" =~ ^[A-Za-z0-9_.-]+$ ]] || die "--map must be a map name such as KF-BioticsLab"
if [ "$MODE" = cd ]; then
    if [ -z "$WORKSHOP_ID" ] && [ -z "$LOCAL_PACKAGE" ]; then die "cd mode needs --workshop-id or --local-package"; fi
    if [ -n "$WORKSHOP_ID" ] && [ -n "$LOCAL_PACKAGE" ]; then die "give --workshop-id or --local-package, not both"; fi
    if [ -n "$WORKSHOP_ID" ] && ! [[ "$WORKSHOP_ID" =~ ^[0-9]+$ ]]; then die "--workshop-id must be the item's number (from its Workshop URL)"; fi
    PREFIX="CDEvolved"; GAMECLASS="CDEvolved.CD_Survival"; NAME="${NAME:-CD Evolved}"
else
    if [ -n "$WORKSHOP_ID$LOCAL_PACKAGE" ]; then die "vanilla mode takes no --workshop-id or --local-package"; fi
    PREFIX="Vanilla"; GAMECLASS="KFGameContent.KFGameInfo_Survival"; NAME="${NAME:-Killing Floor 2}"
fi
PY="${PYTHON:-python3}"
command -v "$PY" >/dev/null || die "python3 is needed (sudo apt install python3)"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
GAME_PORT=$((7777 + INSTANCE - 1)); QUERY_PORT=$((27015 + INSTANCE - 1)); WEB_PORT=$((8080 + INSTANCE - 1))
SUBDIR=""; [ "$INSTANCE" -eq 1 ] || SUBDIR="$PREFIX-$INSTANCE"
SUBARG=""; [ -z "$SUBDIR" ] || SUBARG=" -ConfigSubDir=$SUBDIR"
CHANGED=()

# --- 0. install or update with SteamCMD ----------------------------------------------------
STEAMCMD=""
find_steamcmd() {
    if [ -x "$HOME/steamcmd/steamcmd.sh" ]; then STEAMCMD="$HOME/steamcmd/steamcmd.sh"
    elif command -v steamcmd >/dev/null; then STEAMCMD="$(command -v steamcmd)"
    elif [ -x /usr/games/steamcmd ]; then STEAMCMD=/usr/games/steamcmd
    fi
}
get_steamcmd() {  # find SteamCMD, or download it from Valve
    # with sudo, use the server's own user's home: the start script runs SteamCMD as that user
    local owner=""
    [ "$(id -u)" -ne 0 ] || owner="$(stat -c %U "$DIR" 2>/dev/null || true)"
    if [ -n "$owner" ] && [ "$owner" != root ]; then HOME="$(getent passwd "$owner" | cut -d: -f6)"; else owner=""; fi
    find_steamcmd
    [ -z "$STEAMCMD" ] || return 0
    echo "Downloading SteamCMD (Valve) to $HOME/steamcmd ..."
    mkdir -p "$HOME/steamcmd"
    curl -fsSL https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz | tar -xz -C "$HOME/steamcmd"
    STEAMCMD="$HOME/steamcmd/steamcmd.sh"
    [ -z "$owner" ] || chown -R "$owner:" "$HOME/steamcmd"
}
if [ -n "$WORKSHOP_ID" ] && [ "$INSTALL" -eq 0 ]; then get_steamcmd; fi
if [ "$INSTALL" -eq 1 ]; then
    get_steamcmd
    mkdir -p "$DIR"
    echo "Installing or updating the KF2 server in $DIR (about 30 GB the first time) ..."
    if ! "$STEAMCMD" +force_install_dir "$(cd "$DIR" && pwd)" +login anonymous +app_update 232130 validate +quit; then
        die "SteamCMD failed. On Ubuntu it needs 32-bit libraries: sudo apt install lib32gcc-s1 lib32stdc++6"
    fi
fi

[ -d "$DIR" ] || die "$DIR not found (add --install to install the server there)"
DIR="$(cd "$DIR" && pwd)"
BIN_DIR="$DIR/Binaries/Win64"
BIN="$BIN_DIR/KFGameSteamServer.bin.x86_64"
[ -f "$BIN" ] || die "$BIN not found. --dir must be the KF2 dedicated server folder (SteamCMD app 232130); add --install to install it."
CONFIG_DIR="$DIR/KFGame/Config"; [ -z "$SUBDIR" ] || CONFIG_DIR="$CONFIG_DIR/$SUBDIR"
GAME_INI="$CONFIG_DIR/LinuxServer-KFGame.ini"
ENGINE_INI="$CONFIG_DIR/LinuxServer-KFEngine.ini"
WEB_INI="$CONFIG_DIR/KFWeb.ini"

# --- ini editing (python: keeps the file's line endings, writes UTF-16LE when a value needs it)
# ini_edit FILE OP SECTION KEY VALUE [OP SECTION KEY VALUE ...]
#   OP set: one key=value in the section; add: one more line of a list key unless it is there;
#   addfirst: the same, put before the key's other lines. A VALUE of @env:NAME is read from the
#   environment (so a password is never on a command line). Prints "changed" if the file changed.
ini_edit() {
    "$PY" - "$STAMP" "$@" <<'PYEOF'
import os, shutil, sys
stamp, path, ops = sys.argv[1], sys.argv[2], sys.argv[3:]
raw = open(path, 'rb').read()
utf16 = raw[:2] == b'\xff\xfe'
text = raw[2:].decode('utf-16-le') if utf16 else raw.decode('latin-1')
nl = '\r\n' if '\r\n' in text else '\n'
lines = text.split(nl)
end_nl = lines and lines[-1] == ''
if end_nl: lines.pop()

def section(name):
    head = '[' + name + ']'
    s = next((i for i, l in enumerate(lines) if l.strip().lower() == head.lower()), -1)
    if s < 0:
        if lines and lines[-1].strip() != '': lines.append('')
        lines.append(head); s = len(lines) - 1
    e = s + 1
    while e < len(lines) and not lines[e].lstrip().startswith('['): e += 1
    while e - 1 > s and lines[e - 1].strip() == '': e -= 1
    return s, e

def keyof(l):
    return l.split('=', 1)[0].strip().lower() if '=' in l else None

for i in range(0, len(ops), 4):
    op, sec, key, val = ops[i:i + 4]
    if val.startswith('@env:'): val = os.environ[val[5:]]
    s, e = section(sec)
    if op == 'set':
        idx = [j for j in range(s + 1, e) if keyof(lines[j]) == key.lower()]
        if idx:
            lines[idx[0]] = key + '=' + val
            for j in reversed(idx[1:]): del lines[j]
        else:
            lines.insert(e, key + '=' + val)
    else:
        idx = [j for j in range(s + 1, e) if keyof(lines[j]) == key.lower()]
        if any(lines[j].split('=', 1)[1].strip().lower() == val.lower() for j in idx): continue
        lines.insert(idx[0] if (op == 'addfirst' and idx) else e, key + '=' + val)

out = nl.join(lines) + (nl if end_nl else '')
if not utf16:
    try: data = out.encode('latin-1'); ascii_ok = all(ord(c) < 128 for c in out)
    except UnicodeEncodeError: ascii_ok = False
    utf16 = not ascii_ok
data = (b'\xff\xfe' + out.encode('utf-16-le')) if utf16 else out.encode('latin-1')
if data != raw:
    if not os.path.exists(path + '.bak-' + stamp): shutil.copy2(path, path + '.bak-' + stamp)
    open(path, 'wb').write(data)
    print('changed')
PYEOF
}
note_changed() {  # note_changed TEXT: add to the summary once
    local c; for c in "${CHANGED[@]+"${CHANGED[@]}"}"; do [ "$c" = "$1" ] && return; done
    CHANGED+=("$1")
}
edit() {  # edit FILE ...: ini_edit and note the file if it changed
    if [ "$(ini_edit "$@")" = changed ]; then note_changed "$1"; fi
}

# --- 1. config files (made by the server's first start) ------------------------------------
missing_config() { [ ! -f "$GAME_INI" ] || [ ! -f "$ENGINE_INI" ] || [ ! -f "$WEB_INI" ]; }
if missing_config; then
    echo "The config files are not there yet: starting the server once to make them ..."
    ( cd "$BIN_DIR" && exec "./KFGameSteamServer.bin.x86_64" "$MAP" -Port=$GAME_PORT -QueryPort=$QUERY_PORT -WebAdminPort=$WEB_PORT${SUBARG} ) >/dev/null 2>&1 &
    pid=$!
    waited=0
    while missing_config && [ "$waited" -lt "$INIT_TIMEOUT" ]; do
        kill -0 "$pid" 2>/dev/null || break
        sleep 3; waited=$((waited + 3))
    done
    sleep 5
    if kill -0 "$pid" 2>/dev/null; then
        kill "$pid" 2>/dev/null || true
        for _ in 1 2 3 4 5 6 7 8 9 10; do kill -0 "$pid" 2>/dev/null || break; sleep 1; done
        kill -9 "$pid" 2>/dev/null || true
    fi
    wait "$pid" 2>/dev/null || true
    missing_config && die "the server did not write its config files in $CONFIG_DIR (see $DIR/KFGame/Logs/Launch.log)"
fi

# --- 2. CD Evolved itself --------------------------------------------------------------------
# The server cannot download Workshop items by itself any more (its old Steam library gets "Access
# Denied", and SteamCMD's newer one crashes it), so the start script fetches the item with SteamCMD
# into the folder the server looks in. Undo the links that earlier versions of this script made.
for f in "$DIR/linux64/steamclient.so" "$DIR/Binaries/Win64/lib64/steamclient.so" "$DIR/steamclient.so"; do
    if [ -L "$f" ] && [ -f "$f.orig" ]; then rm "$f"; mv "$f.orig" "$f"; note_changed "$f (KF2's own file put back)"; fi
done

if [ "$MODE" = cd ]; then
    if [ -n "$WORKSHOP_ID" ]; then
        edit "$ENGINE_INI" \
            addfirst IpDrv.TcpNetDriver DownloadManagers OnlineSubsystemSteamworks.SteamWorkshopDownload \
            add OnlineSubsystemSteamworks.KFWorkshopSteamworks ServerSubscribedWorkshopItems "$WORKSHOP_ID"
    else
        PKG="$(cd "$LOCAL_PACKAGE" && pwd)"
        [ -f "$PKG/BrewedPC/CDEvolved.u" ] || die "$PKG/BrewedPC/CDEvolved.u not found. Make the package with tools/Make-Dist.ps1 first."
        mkdir -p "$DIR/KFGame/BrewedPC/CDEvolved"
        cp -rf "$PKG/BrewedPC/"* "$DIR/KFGame/BrewedPC/CDEvolved/"
        if [ -d "$PKG/Localization" ]; then
            for d in "$PKG/Localization"/*/; do
                lang="$(basename "$d")"
                mkdir -p "$DIR/KFGame/Localization/$lang"
                cp -f "$d"* "$DIR/KFGame/Localization/$lang/"
            done
        fi
        note_changed "$DIR/KFGame/BrewedPC/CDEvolved (copied from $PKG)"
    fi

    # welcome screen pictures (CD_Welcome), served from KFGame/Web by the server's web server
    if [ -z "$WEB_DIR" ]; then
        if [ -d "$SCRIPT_DIR/Web" ]; then WEB_DIR="$SCRIPT_DIR/Web"
        elif [ -d "$SCRIPT_DIR/../config/web" ]; then WEB_DIR="$SCRIPT_DIR/../config/web"
        fi
    fi
    if [ -n "$WEB_DIR" ] && [ -d "$WEB_DIR" ]; then
        WEB_DIR="$(cd "$WEB_DIR" && pwd)"
        while IFS= read -r -d '' f; do
            to="$DIR/KFGame/Web/${f#"$WEB_DIR"/}"
            if [ ! -f "$to" ] || ! cmp -s "$f" "$to"; then
                mkdir -p "$(dirname "$to")"; cp -f "$f" "$to"; note_changed "$to"
            fi
        done < <(find "$WEB_DIR" -type f -print0)
    else
        echo "warning: no welcome screen pictures found (use --web-dir); the welcome screen shows its moving waveform only." >&2
    fi
fi

# --- 3. WebAdmin, server name, admin password, takeover --------------------------------------
edit "$WEB_INI" set IpDrv.WebServer bEnabled true set IpDrv.WebServer ListenPort "$WEB_PORT"

PW_PATH="$DIR/$PREFIX-$INSTANCE-admin.txt"
if [ -n "$PWFILE" ]; then
    KF2_ADMIN_PW="$(head -n 1 "$PWFILE" | tr -d '\r' | xargs)"
    [ -n "$KF2_ADMIN_PW" ] || die "$PWFILE has no password on its first line"
    PW_NOTE="the password in $PWFILE"
elif [ -f "$PW_PATH" ]; then
    KF2_ADMIN_PW="$(head -n 1 "$PW_PATH" | tr -d '\r')"
    PW_NOTE="the password in $PW_PATH (kept from the last run)"
else
    KF2_ADMIN_PW="$("$PY" -c 'import secrets; a="abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789"; print("".join(secrets.choice(a) for _ in range(16)))')"
    ( umask 077; printf '%s\n' "$KF2_ADMIN_PW" > "$PW_PATH" )
    chmod 600 "$PW_PATH"
    PW_NOTE="a new password, saved in $PW_PATH"
fi
case "$KF2_ADMIN_PW" in *[[:space:]\"]*) die "the admin password must not contain spaces or double quotes" ;; esac
export KF2_ADMIN_PW KF2_SERVER_NAME="$NAME"
edit "$GAME_INI" \
    set Engine.GameReplicationInfo ServerName @env:KF2_SERVER_NAME \
    set Engine.AccessControl AdminPassword @env:KF2_ADMIN_PW
unset KF2_ADMIN_PW
TAKEOVER_VALUE=FALSE; [ "$TAKEOVER" = off ] || TAKEOVER_VALUE=TRUE
edit "$ENGINE_INI" set Engine.GameEngine bUsedForTakeover "$TAKEOVER_VALUE"

# --- 4. start script and systemd unit ----------------------------------------------------------
LOWER="$(echo "$PREFIX" | tr '[:upper:]' '[:lower:]')"
URL="${MAP}?Game=${GAMECLASS}?Difficulty=${DIFFICULTY}?GameLength=${LENGTH}?MaxPlayers=${PLAYERS}"
START="$DIR/start-$LOWER-$INSTANCE.sh"
FETCH=""
if [ -n "$WORKSHOP_ID" ]; then
    FETCH="# Fetch or update CD Evolved from the Workshop. When that fails, the copy from last time is used.
ITEM=steamapps/workshop/content/232090/$WORKSHOP_ID
CACHE=../../KFGame/Cache/$WORKSHOP_ID
(
    flock -w 150 9
    timeout 120 '$STEAMCMD' +force_install_dir \"\$PWD\" +login anonymous +workshop_download_item 232090 $WORKSHOP_ID +quit </dev/null
    [ -f \"\$ITEM/BrewedPC/CDEvolved.u\" ] || echo 'CD Evolved could not be fetched from the Workshop.' >&2
    # the server keeps using its own copy of the item, even an outdated one: drop it when it differs
    if [ -d \"\$ITEM/BrewedPC\" ] && [ -d \"\$CACHE\" ] && { ! diff -rq \"\$ITEM/BrewedPC\" \"\$CACHE/0/BrewedPC\" >/dev/null || LC_ALL=C diff -rq \"\$ITEM/Localization\" ../../KFGame/Localization | grep -v '^Only in \.\./' | grep -q .; }; then rm -rf \"\$CACHE\"; fi
) 9>.workshop-$WORKSHOP_ID.lock
"
fi
START_TEXT="#!/usr/bin/env bash
# $NAME, instance $INSTANCE (written by new-cdserver.sh). Ports: game $GAME_PORT/udp, query $QUERY_PORT/udp, WebAdmin $WEB_PORT/tcp.
cd \"\$(dirname \"\$0\")/Binaries/Win64\" || exit 1
${FETCH}exec ./KFGameSteamServer.bin.x86_64 '$URL' -Port=$GAME_PORT -QueryPort=$QUERY_PORT -WebAdminPort=$WEB_PORT$SUBARG
"
if [ ! -f "$START" ] || [ "$(cat "$START")"$'\n' != "$START_TEXT" ]; then
    printf '%s' "$START_TEXT" > "$START"; note_changed "$START"
fi
chmod +x "$START"

UNIT_NAME="kf2-$LOWER-$INSTANCE.service"
UNIT="$DIR/$UNIT_NAME"

# health check (#50): restarts the server when the WebAdmin has not answered three minutes in a
# row (after four minutes of start-up), and sends a Discord notice when it crashed or hung
HEALTH="$DIR/health-$LOWER-$INSTANCE.sh"
HOOK="$DIR/$PREFIX-$INSTANCE-webhook.txt"
HEALTH_TEXT="#!/usr/bin/env bash
# health check of $NAME, instance $INSTANCE (written by new-cdserver.sh, ROADMAP #50).
#   health-$LOWER-$INSTANCE.sh check     every minute from kf2-$LOWER-$INSTANCE-health.timer (root)
#   health-$LOWER-$INSTANCE.sh stopped   after each stop of the server (ExecStopPost)
UNIT='$UNIT_NAME'
STATE='$DIR/.health-$LOWER-$INSTANCE'
HOOK='$HOOK'
notify() {
    [ -s \"\$HOOK\" ] || return 0
    URL=\"\$(head -n 1 \"\$HOOK\" | tr -d '[:space:]')\"
    case \"\$URL\" in https://discord.com/api/webhooks/*|https://discordapp.com/api/webhooks/*) ;; *) return 0 ;; esac
    curl -s -m 15 -H 'Content-Type: application/json' -d \"{\\\"content\\\": \\\"\$1\\\"}\" \"\$URL\" >/dev/null || true
}
case \"\${1:-check}\" in
stopped)
    [ \"\${SERVICE_RESULT:-success}\" = success ] || notify \"$NAME (instance $INSTANCE) stopped: \$SERVICE_RESULT \${EXIT_STATUS:-}. systemd restarts it.\"
    ;;
check)
    systemctl is-active --quiet \"\$UNIT\" || exit 0
    SINCE=\$(systemctl show -p ActiveEnterTimestamp --value \"\$UNIT\")
    [ -n \"\$SINCE\" ] && [ \$(( \$(date +%s) - \$(date -d \"\$SINCE\" +%s) )) -lt 240 ] && exit 0
    if curl -s -o /dev/null -m 10 http://127.0.0.1:$WEB_PORT/; then echo 0 > \"\$STATE\"; exit 0; fi
    N=\$(( \$(cat \"\$STATE\" 2>/dev/null || echo 0) + 1 ))
    echo \"\$N\" > \"\$STATE\"
    if [ \"\$N\" -ge 3 ]; then
        echo 0 > \"\$STATE\"
        notify \"$NAME (instance $INSTANCE) did not answer for 3 minutes: restarting it.\"
        systemctl restart \"\$UNIT\"
    fi
    ;;
esac
"
if [ ! -f "$HEALTH" ] || [ "$(cat "$HEALTH")"$'\n' != "$HEALTH_TEXT" ]; then
    printf '%s' "$HEALTH_TEXT" > "$HEALTH"; note_changed "$HEALTH"
fi
chmod +x "$HEALTH"
HEALTH_UNIT_NAME="kf2-$LOWER-$INSTANCE-health.service"
HEALTH_TIMER_NAME="kf2-$LOWER-$INSTANCE-health.timer"
HEALTH_UNIT_TEXT="[Unit]
Description=Health check of $NAME (KF2 server, instance $INSTANCE)

[Service]
Type=oneshot
ExecStart=$HEALTH check
"
HEALTH_TIMER_TEXT="[Unit]
Description=Health check of $NAME every minute

[Timer]
OnBootSec=5min
OnUnitActiveSec=1min

[Install]
WantedBy=timers.target
"
for pair in "$HEALTH_UNIT_NAME|HEALTH_UNIT_TEXT" "$HEALTH_TIMER_NAME|HEALTH_TIMER_TEXT"; do
    F="$DIR/${pair%%|*}"; T="${pair##*|}"; T="${!T}"
    if [ ! -f "$F" ] || [ "$(cat "$F")"$'\n' != "$T" ]; then
        printf '%s' "$T" > "$F"; note_changed "$F"
    fi
done
RUN_USER="$(stat -c %U "$DIR" 2>/dev/null || id -un)"
UNIT_TEXT="[Unit]
Description=$NAME (KF2 server, instance $INSTANCE)
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$RUN_USER
WorkingDirectory=$DIR
ExecStart=$START
ExecStopPost=$HEALTH stopped
Restart=on-failure
RestartSec=15

[Install]
WantedBy=multi-user.target
"
if [ ! -f "$UNIT" ] || [ "$(cat "$UNIT")"$'\n' != "$UNIT_TEXT" ]; then
    printf '%s' "$UNIT_TEXT" > "$UNIT"; note_changed "$UNIT"
fi
SYSTEMD_NOTE="not installed; to start it with the machine, restart it when it stops or hangs:
                  sudo cp '$UNIT' '$DIR/$HEALTH_UNIT_NAME' '$DIR/$HEALTH_TIMER_NAME' /etc/systemd/system/ && sudo systemctl daemon-reload && sudo systemctl enable --now $UNIT_NAME $HEALTH_TIMER_NAME"
if [ "$SYSTEMD" -eq 1 ]; then
    if [ "$(id -u)" -eq 0 ]; then
        cp -f "$UNIT" "/etc/systemd/system/$UNIT_NAME"
        cp -f "$DIR/$HEALTH_UNIT_NAME" "$DIR/$HEALTH_TIMER_NAME" /etc/systemd/system/
        systemctl daemon-reload
        systemctl enable "$UNIT_NAME" >/dev/null
        systemctl enable --now "$HEALTH_TIMER_NAME" >/dev/null
        SYSTEMD_NOTE="installed and enabled, with the health check (start it now: sudo systemctl start $UNIT_NAME)"
    else
        echo "warning: --systemd needs root (run the script with sudo, or use the commands below)" >&2
    fi
fi

UFW_NOTE="open them in the VPS's packet filter, and in ufw if it is on"
if [ "$UFW" -eq 1 ]; then
    if [ "$(id -u)" -eq 0 ] && command -v ufw >/dev/null; then
        ufw allow "$GAME_PORT/udp" >/dev/null; ufw allow "$QUERY_PORT/udp" >/dev/null; ufw allow "$WEB_PORT/tcp" >/dev/null
        UFW_NOTE="opened in ufw; also open them in the VPS's packet filter"
    else
        echo "warning: --ufw needs root and ufw" >&2
    fi
fi

# --- summary -------------------------------------------------------------------------------------
echo
echo "$NAME (instance $INSTANCE, $MODE) is set up in $DIR"
if [ "$MODE" = cd ]; then
    if [ -n "$WORKSHOP_ID" ]; then echo "  CD Evolved:   Workshop item $WORKSHOP_ID (fetched with SteamCMD each time the server starts)"
    else echo "  CD Evolved:   local copy (players need the same files)"; fi
else
    echo "  Game:         plain KF2 Survival, no mods"
fi
echo "  Settings:     $MAP, difficulty $DIFFICULTY, length $LENGTH, $PLAYERS players, takeover $TAKEOVER"
echo "  Config:       $CONFIG_DIR"
echo "  Ports:        game $GAME_PORT/udp, query $QUERY_PORT/udp, WebAdmin $WEB_PORT/tcp: $UFW_NOTE"
echo "  WebAdmin:     http://<this server>:$WEB_PORT/ServerAdmin/  user Admin, $PW_NOTE"
echo "  Start:        $START"
echo "  systemd:      $SYSTEMD_NOTE"
if [ "${#CHANGED[@]}" -eq 0 ]; then
    echo "  Changed:      nothing (already set up)"
else
    first=1
    for c in "${CHANGED[@]}"; do
        if [ $first -eq 1 ]; then echo "  Changed:      $c"; first=0; else echo "                $c"; fi
    done
fi
