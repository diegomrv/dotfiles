# Machine-specific zsh config for bahamut (Mac mini M4 -- home, headless dev box)
# Tracked in git. NON-SECRET config only -- secrets go in ~/.zshrc.local

# (nothing machine-specific: the Dock SSD and its ~dock shortcut moved to sisyphus)

# Warn when the daily backup (mainframe/tools/backup) hasn't finished in two days
() {
  local f=~/.local/state/mainframe-backup/last-success last=0
  [[ -r $f ]] && last=$(<$f)
  (( $(date +%s) - last > 172800 )) &&
    print -P "%F{red}Backup to kraken: last success was more than 2 days ago (see ~/Library/Logs/mainframe-backup.log)%f"
  return 0
}
