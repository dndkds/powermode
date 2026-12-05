#!/bin/bash
# Usage: sudo ./apply_mode.sh <stock|balanced|max>
set -e

DIR="$(cd "$(dirname "$0")" && pwd)"
MODE="${1:-max}"
KEEPALIVE="${2:-}"
CONSOLE_USER=$(stat -f%Su /dev/console)
UID_NUM=$(id -u "$CONSOLE_USER")
USER_HOME=$(eval echo "~$CONSOLE_USER")
VS="${VOLTAGESHIFT_BIN:-$USER_HOME/Downloads/VoltageShift/voltageshift}"
if [ ! -x "$VS" ] && [ -x "$DIR/voltageshift" ]; then
    VS="$DIR/voltageshift"
fi
MMIO="$DIR/mmioshift"
MMIO_KEXT="$DIR/MMIOShift.kext"

# Ensure MMIOShift.kext is loaded
if ! kextstat 2>/dev/null | grep -q "com.local.MMIOShift"; then
    if [ -d "$MMIO_KEXT" ]; then
        kmutil load -p "$MMIO_KEXT" >/dev/null 2>&1 || true
    fi
fi

case "$MODE" in
    eco)
        pmset -a lowpowermode 1 >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAppSleepDisabled -bool NO >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool true >/dev/null 2>&1 || true
        defaults write com.apple.universalaccess reduceTransparency -bool false >/dev/null 2>&1 || true
        defaults write com.apple.universalaccess reduceMotion -bool false >/dev/null 2>&1 || true
        if [ "$KEEPALIVE" != "keepalive" ]; then
            sysctl -w kern.maxvnodes=132096 >/dev/null 2>&1 || true
            mdutil -i on / >/dev/null 2>&1 || true
            for agent in com.apple.photoanalysisd com.apple.mediaanalysisd com.apple.siriknowledged com.apple.suggestd com.apple.knowledge-agent com.apple.triald; do
                launchctl bootstrap "gui/$UID_NUM" "/System/Library/LaunchAgents/$agent.plist" >/dev/null 2>&1 || true
            done
        fi
        "$VS" turbo 0 >/dev/null 2>&1 || true
        "$VS" write 0x1FC 0x64005F >/dev/null 2>&1 || true
        "$VS" write 0x774 0xC8232704 >/dev/null 2>&1 || true
        "$MMIO" setpl 10 15 >/dev/null 2>&1 || true
        launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.thermald.plist >/dev/null 2>&1 || true
        ;;
    stock)
        pmset -a lowpowermode 0 >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAppSleepDisabled -bool NO >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool true >/dev/null 2>&1 || true
        defaults write com.apple.universalaccess reduceTransparency -bool false >/dev/null 2>&1 || true
        defaults write com.apple.universalaccess reduceMotion -bool false >/dev/null 2>&1 || true
        if [ "$KEEPALIVE" != "keepalive" ]; then
            sysctl -w kern.maxvnodes=132096 >/dev/null 2>&1 || true
            mdutil -i on / >/dev/null 2>&1 || true
            for agent in com.apple.photoanalysisd com.apple.mediaanalysisd com.apple.siriknowledged com.apple.suggestd com.apple.knowledge-agent com.apple.triald; do
                launchctl bootstrap "gui/$UID_NUM" "/System/Library/LaunchAgents/$agent.plist" >/dev/null 2>&1 || true
            done
        fi
        "$VS" turbo 1 >/dev/null 2>&1 || true
        "$VS" write 0x1FC 0x64005F >/dev/null 2>&1 || true
        "$VS" write 0x774 0x90232704 >/dev/null 2>&1 || true
        "$MMIO" setpl 15 25 >/dev/null 2>&1 || true
        launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.thermald.plist >/dev/null 2>&1 || true
        ;;
    balanced)
        pmset -a lowpowermode 0 >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAppSleepDisabled -bool NO >/dev/null 2>&1 || true
        "$VS" turbo 1 >/dev/null 2>&1 || true
        "$VS" write 0x1FC 0x64005E >/dev/null 2>&1 || true
        "$VS" write 0x774 0x40272704 >/dev/null 2>&1 || true
        "$MMIO" setpl 25 35 >/dev/null 2>&1 || true
        launchctl bootout system /System/Library/LaunchDaemons/com.apple.thermald.plist >/dev/null 2>&1 || true
        ;;
    max)
        pmset -a lowpowermode 0 >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAppSleepDisabled -bool YES >/dev/null 2>&1 || true
        "$VS" turbo 1 >/dev/null 2>&1 || true
        "$VS" write 0x1FC 0x64005E >/dev/null 2>&1 || true
        "$VS" write 0x774 0x00272714 >/dev/null 2>&1 || true
        "$MMIO" setpl 35 45 >/dev/null 2>&1 || true
        launchctl bootout system /System/Library/LaunchDaemons/com.apple.thermald.plist >/dev/null 2>&1 || true
        ;;
    ultra)
        pmset -a lowpowermode 0 >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAppSleepDisabled -bool YES >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSAutomaticWindowAnimationsEnabled -bool false >/dev/null 2>&1 || true
        defaults write NSGlobalDomain NSWindowResizeTime -float 0.001 >/dev/null 2>&1 || true
        defaults write com.apple.dock launchanim -bool false >/dev/null 2>&1 || true
        defaults write com.apple.dock expose-animation-duration -float 0.05 >/dev/null 2>&1 || true
        defaults write com.apple.dock autohide-time-modifier -float 0 >/dev/null 2>&1 || true
        defaults write com.apple.universalaccess reduceTransparency -bool true >/dev/null 2>&1 || true
        defaults write com.apple.universalaccess reduceMotion -bool true >/dev/null 2>&1 || true
        if [ "$KEEPALIVE" != "keepalive" ]; then
            sysctl -w kern.maxvnodes=262144 >/dev/null 2>&1 || true
            mdutil -i off / >/dev/null 2>&1 || true
            for agent in com.apple.photoanalysisd com.apple.mediaanalysisd com.apple.siriknowledged com.apple.suggestd com.apple.knowledge-agent com.apple.triald; do
                launchctl bootout "gui/$UID_NUM/$agent" >/dev/null 2>&1 || true
            done
            killall Dock >/dev/null 2>&1 || true
            xattr -dr com.apple.quarantine /Applications/*.app >/dev/null 2>&1 || true
            (
                FREQ_FILE="$USER_HOME/Library/Application Support/PowerModeMenu/frequent_apps.txt"
                if [ -f "$FREQ_FILE" ]; then
                    while IFS= read -r app_path; do
                        [ -d "$app_path/Contents/MacOS" ] && find "$app_path/Contents/MacOS" "$app_path/Contents/Frameworks" -maxdepth 3 -type f 2>/dev/null | xargs cat >/dev/null 2>&1 || true
                    done < "$FREQ_FILE"
                else
                    for app in "Brave Browser.app" "Firefox.app" "Telegram.app" "Antigravity.app" "Obsidian.app" "ChatGPT.app" "Safari.app"; do
                        [ -d "/Applications/$app/Contents/MacOS" ] && find "/Applications/$app/Contents/MacOS" "/Applications/$app/Contents/Frameworks" -maxdepth 3 -type f 2>/dev/null | xargs cat >/dev/null 2>&1 || true
                    done
                fi
            ) &
        fi
        for proc in mds_stores mds photoanalysisd mediaanalysisd; do
            for pid in $(pgrep -x "$proc" 2>/dev/null); do
                renice +20 -p "$pid" >/dev/null 2>&1 || true
            done
        done
        "$VS" turbo 1 >/dev/null 2>&1 || true
        "$VS" write 0x1FC 0x64005E >/dev/null 2>&1 || true
        "$VS" write 0x774 0x00272725 >/dev/null 2>&1 || true
        "$MMIO" setpl 45 60 >/dev/null 2>&1 || true
        launchctl bootout system /System/Library/LaunchDaemons/com.apple.thermald.plist >/dev/null 2>&1 || true
        ;;
    *)
        echo "Unknown mode: $MODE"
        exit 1
        ;;
esac

echo "Applied mode: $MODE"
