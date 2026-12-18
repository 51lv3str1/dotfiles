# Login shells. .zshenv already sourced env.sh, but the system zprofile
# runs in between and may rebuild PATH -- macOS's path_helper puts the system
# dirs ahead of brew -- so source it again to put PATH back in order.

[ -r "$HOME/.config/shell/env.sh" ] && . "$HOME/.config/shell/env.sh"
