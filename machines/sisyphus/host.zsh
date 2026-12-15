# Machine-specific zsh config for sisyphus (Mac mini M6 -- home, main desktop)
# Tracked in git. NON-SECRET config only -- secrets go in ~/.zshrc.local

# Named directory shortcut for the Dock NVMe SSD (use ~dock)
hash -d dock=/Volumes/Dock

# Fast-forwarded at most every 12 h when a shell opens (conf.d/autopull.zsh)
AUTOPULL=(~/dotfiles)
