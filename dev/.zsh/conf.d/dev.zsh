# dev package (workstations): Node, PHP, localdev, worktrunk

alias artisan="php artisan"
alias sail='sh $([ -f sail ] && echo sail || echo vendor/bin/sail)'

export PATH="$PATH:$HOME/.composer/vendor/bin"

# pnpm. Different installers have used $PNPM_HOME and $PNPM_HOME/bin as the global
# bin dir, so add whichever actually exists.
export PNPM_HOME="$HOME/Library/pnpm"
for _d in "$PNPM_HOME" "$PNPM_HOME/bin"; do
  if [[ -d "$_d" ]]; then
    case ":$PATH:" in
      *":$_d:"*) ;;
      *) export PATH="$_d:$PATH" ;;
    esac
  fi
done
unset _d

# keg-only mysql CLI (replaces removed mysql@8.0)
[[ -d "$HOMEBREW_PREFIX/opt/mysql-client/bin" ]] && export PATH="$HOMEBREW_PREFIX/opt/mysql-client/bin:$PATH"

# PHP CLI = Homebrew php@8.4, the version localdev's php-fpm serves *.test with
# (Herd retired 2026-10-05; see ~/projects/code/localdev)
[[ -d "$HOMEBREW_PREFIX/opt/php@8.4/bin" ]] && export PATH="$HOMEBREW_PREFIX/opt/php@8.4/bin:$PATH"

# localdev: wt (worktrees that boot) and dev (JS dev server at <folder>.test)
[[ -d "$HOME/projects/code/localdev/bin" ]] && export PATH="$HOME/projects/code/localdev/bin:$PATH"

# LM Studio CLI (lms)
[[ -d "$HOME/.lmstudio/bin" ]] && export PATH="$PATH:$HOME/.lmstudio/bin"

# gcloud/gsutil/bq tab completion (brew cask gcloud-cli). Needs compinit, which .zshrc ran already.
[[ -f "$HOMEBREW_PREFIX/share/google-cloud-sdk/completion.zsh.inc" ]] && source "$HOMEBREW_PREFIX/share/google-cloud-sdk/completion.zsh.inc"

# Node versions: fnm (Brewfile), which replaced nvm on 2026-12-17. On every cd: inside a
# folder with .nvmrc or .node-version (here or above), use that version and install it if
# missing; anywhere else, go back to the default. Same as the old nvm hook, minus its 0.2 s
# per shell. package.json "engines" is ignored, as nvm did.
if command -v fnm >/dev/null 2>&1; then
  eval "$(fnm env --shell zsh --version-file-strategy=recursive --resolve-engines=false)"

  _fnm_follow_dir() {
    local d=$PWD
    while [[ -n $d ]]; do
      if [[ -f $d/.nvmrc || -f $d/.node-version ]]; then
        fnm use --install-if-missing --silent-if-unchanged
        return
      fi
      d=${d%/*}
    done
    fnm use default --silent-if-unchanged
  }

  autoload -U add-zsh-hook
  add-zsh-hook chpwd _fnm_follow_dir
  _fnm_follow_dir
fi

# worktrunk's shell hook; skipped for localdev's own `wt` (~/projects/code/localdev)
if command -v wt >/dev/null 2>&1 && [[ $(command -v wt) != */localdev/bin/wt ]]; then eval "$(command wt config shell init zsh)"; fi
