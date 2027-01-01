#!/usr/bin/env bash
# 三端（ubuntu / debian / termux）~/Projects 双向同步
#
# 用法:
#   ./sync.sh                  探测并同步一次
#   ./sync.sh --probe          只探测三端 ~/Projects 状态
#   ./sync.sh --quiet          静默同步（供定时器调用）
#   ./sync.sh --loop           后台循环同步（无 systemd 的设备，如 Termux）
#   ./sync.sh --install-auto   安装并启用自动同步
#   ./sync.sh --uninstall-auto 卸载自动同步
#
# 同步策略：对每个在线设备先拉取、再推送；rsync -u 使较新文件胜出；
# 不传播删除（离线设备上的旧副本不会误删新文件）。
set -euo pipefail

PEERS=(ubuntu debian termux)
INTERVAL="${SYNC_INTERVAL:-180}"
MODE="once"
QUIET=0

for arg in "$@"; do
    case "$arg" in
        --probe)          MODE="probe" ;;
        --quiet)          QUIET=1 ;;
        --loop)           MODE="loop" ;;
        --install-auto)   MODE="install-auto" ;;
        --uninstall-auto) MODE="uninstall-auto" ;;
        -h|--help)        sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)                echo "未知参数: $arg" >&2; exit 1 ;;
    esac
done

log() { (( QUIET )) || printf '[sync] %s\n' "$*"; }
err() { printf '[sync] 警告: %s\n' "$*" >&2; }

is_termux() { [[ -d /data/data/com.termux/files/usr ]]; }

detect_self() {
    if [[ -n "${SYNC_SELF:-}" ]]; then
        echo "$SYNC_SELF"
    elif is_termux; then
        echo "termux"
    else
        case "$(hostname 2>/dev/null || true)" in
            debian)    echo "debian" ;;
            maxtensor) echo "ubuntu" ;;
            *)         hostname 2>/dev/null || echo "unknown" ;;
        esac
    fi
}
SELF="$(detect_self)"

SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=4)
RSYNC_OPTS=(-rlpt --no-owner --no-group --partial -u --human-readable)
RSYNC_SSH="ssh -o BatchMode=yes -o ConnectTimeout=6"

# 探测单个对端：返回“在线/离线 + ~/Projects 状态”
probe_peer() {
    local host="$1" out
    if out=$(ssh "${SSH_OPTS[@]}" "$host" \
        'if [ -d "$HOME/Projects" ]; then
             n=$(ls -A "$HOME/Projects" 2>/dev/null | wc -l | tr -d " ")
             echo "在线，~/Projects 存在（${n} 项）"
         else
             echo "在线，~/Projects 不存在"
         fi' 2>/dev/null); then
        echo "$out"
    else
        echo "离线/不可达"
    fi
}

probe_all() {
    local host
    if [[ -d "$HOME/Projects" ]]; then
        printf '  %-7s (本机): 存在 ~/Projects（%s 项）\n' \
            "$SELF" "$(ls -A "$HOME/Projects" 2>/dev/null | wc -l | tr -d ' ')"
    else
        printf '  %-7s (本机): ~/Projects 不存在\n' "$SELF"
    fi
    for host in "${PEERS[@]}"; do
        [[ "$host" == "$SELF" ]] && continue
        printf '  %-7s: %s\n' "$host" "$(probe_peer "$host")"
    done
}

# 双向合并：先从所有在线对端拉取（较新的进本机），合并后再统一推送，
# 这样从后一个对端拉到的新文件也能在同一轮里发给前面的对端。
sync_once() {
    local host
    local online=()
    mkdir -p "$HOME/Projects"
    log "开始同步 ~/Projects（本机: $SELF）"

    for host in "${PEERS[@]}"; do
        [[ "$host" == "$SELF" ]] && continue
        if ! ssh "${SSH_OPTS[@]}" "$host" true 2>/dev/null; then
            log "$host: 离线，跳过"
            continue
        fi
        if ! ssh "${SSH_OPTS[@]}" "$host" 'command -v rsync >/dev/null'; then
            err "$host: 未安装 rsync，跳过"
            continue
        fi
        ssh "${SSH_OPTS[@]}" "$host" 'mkdir -p "$HOME/Projects"' 2>/dev/null || true
        online+=("$host")
    done

    for host in "${online[@]}"; do
        log "$host: 拉取"
        if ! rsync "${RSYNC_OPTS[@]}" -e "$RSYNC_SSH" "$host:Projects/" "$HOME/Projects/"; then
            err "$host: 拉取失败"
        fi
    done
    for host in "${online[@]}"; do
        log "$host: 推送"
        if ! rsync "${RSYNC_OPTS[@]}" -e "$RSYNC_SSH" "$HOME/Projects/" "$host:Projects/"; then
            err "$host: 推送失败"
        fi
    done
    log "同步完成"
}

LOCK_DIR="${TMPDIR:-/tmp}"
RUN_LOCK="$LOCK_DIR/projects-sync.run.lock"
LOOP_LOCK="$LOCK_DIR/projects-sync.loop.lock"

# 加锁执行，避免定时器与手动同步重叠
run_locked() {
    if command -v flock >/dev/null; then
        (
            flock -n 9 || { log "已有同步在运行，跳过"; exit 0; }
            "$@"
        ) 9>"$RUN_LOCK"
    else
        "$@"
    fi
}

loop_mode() {
    if command -v flock >/dev/null; then
        exec 8>"$LOOP_LOCK"
        if ! flock -n 8; then
            log "同步循环已在运行"
            exit 0
        fi
    fi
    log "进入循环同步，间隔 ${INTERVAL}s"
    while true; do
        run_locked sync_once || err "本轮同步出错，稍后重试"
        sleep "$INTERVAL"
    done
}

SCRIPT_PATH="$(readlink -f "$0")"

install_auto_systemd() {
    local unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
    mkdir -p "$unit_dir"
    cat > "$unit_dir/projects-sync.service" <<EOF
[Unit]
Description=Sync ~/Projects across ubuntu/debian/termux

[Service]
Type=oneshot
ExecStart=$SCRIPT_PATH --quiet
EOF
    cat > "$unit_dir/projects-sync.timer" <<EOF
[Unit]
Description=Periodically sync ~/Projects

[Timer]
OnBootSec=1min
OnUnitActiveSec=${INTERVAL}s
AccuracySec=30s
Persistent=true

[Install]
WantedBy=timers.target
EOF
    systemctl --user daemon-reload
    systemctl --user enable --now projects-sync.timer
    log "已启用 systemd 用户定时器（每 ${INTERVAL}s）: projects-sync.timer"
}

install_auto_termux() {
    if ! command -v rsync >/dev/null; then
        log "安装 rsync..."
        pkg install -y rsync
    fi
    setsid nohup "$SCRIPT_PATH" --loop >/dev/null 2>&1 < /dev/null &
    sleep 1
    # Termux 应用重启/重新登录时自动拉起循环（设备本地文件，不入库）
    local hook="$HOME/.zshrc_local"
    local marker="# projects-sync autostart"
    if ! grep -qF "$marker" "$hook" 2>/dev/null; then
        cat >> "$hook" <<EOF

$marker
if [[ -x "$SCRIPT_PATH" ]]; then
    setsid nohup "$SCRIPT_PATH" --loop >/dev/null 2>&1 < /dev/null &
fi
EOF
    fi
    log "已启动 Termux 后台循环同步（间隔 ${INTERVAL}s），并写入 ~/.zshrc_local 自启动"
}

uninstall_auto() {
    if ! is_termux && command -v systemctl >/dev/null; then
        systemctl --user disable --now projects-sync.timer 2>/dev/null || true
        rm -f "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/projects-sync."{service,timer}
        systemctl --user daemon-reload 2>/dev/null || true
        log "已移除 systemd 用户定时器"
    fi
    if is_termux; then
        pkill -f "$SCRIPT_PATH --loop" 2>/dev/null || true
        if [[ -f "$HOME/.zshrc_local" ]]; then
            awk '
                /^# projects-sync autostart$/ { skip = 1 }
                skip && /^fi$/ { skip = 0; next }
                !skip
            ' "$HOME/.zshrc_local" > "$HOME/.zshrc_local.tmp" \
                && mv "$HOME/.zshrc_local.tmp" "$HOME/.zshrc_local"
        fi
        log "已停止 Termux 循环同步并移除 ~/.zshrc_local 钩子"
    fi
}

case "$MODE" in
    probe)          probe_all ;;
    once)           run_locked sync_once ;;
    loop)           loop_mode ;;
    install-auto)
        if is_termux; then install_auto_termux; else install_auto_systemd; fi
        probe_all ;;
    uninstall-auto) uninstall_auto ;;
esac
