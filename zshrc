# ZSH config
export ZSH="$HOME/.oh-my-zsh"
HYPHEN_INSENSITIVE="true"
export UPDATE_ZSH_DAYS=14
HIST_STAMPS="yyyy-mm-dd"

# Oh-my-zsh config (add more in ~/.zsh/extra_config.zsh to avoid cluttering git diff)
plugins=(git fzf dnf foot gitfast zsh-autosuggestions)

# Default editor in different environments (change in ~/.zsh/extra_config.zsh)
export SUDO_EDITOR=vim
export EDITOR=vim
export GUI_EDITOR=code

source $ZSH/oh-my-zsh.sh

# My custom aliases and functions
source $HOME/.zsh/aliases.zsh

# Load custom configuration
if [[ -f ~/.zsh/extra_config.zsh ]]; then
  source ~/.zsh/extra_config.zsh
fi

# pnpm
export PNPM_HOME="$HOME/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

# >>> conda initialize >>>
# !! Contents within this block are managed by 'conda init' !!
__conda_setup="$("$HOME/miniconda3/bin/conda" 'shell.zsh' 'hook' 2> /dev/null)"
if [ $? -eq 0 ]; then
    eval "$__conda_setup"
else
    if [ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]; then
        . "$HOME/miniconda3/etc/profile.d/conda.sh"
    else
        export PATH="$HOME/miniconda3/bin:$PATH"
    fi
fi
unset __conda_setup
# <<< conda initialize <<<


# Added by LM Studio CLI (lms)
export PATH="$PATH:$HOME/.lmstudio/bin"
# End of LM Studio CLI section

# The next line updates PATH for the Google Cloud SDK.
if [ -f '/home/mahdi/google-cloud-sdk/path.zsh.inc' ]; then . '/home/mahdi/google-cloud-sdk/path.zsh.inc'; fi

# The next line enables shell command completion for gcloud.
if [ -f '/home/mahdi/google-cloud-sdk/completion.zsh.inc' ]; then . '/home/mahdi/google-cloud-sdk/completion.zsh.inc'; fi
