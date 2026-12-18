# ~/.profile: executed by the command interpreter for login shells.
# This file is not read by bash(1), if ~/.bash_profile or ~/.bash_login
# exists.
# see /usr/share/doc/bash/examples/startup-files for examples.
# the files are located in the bash-doc package.

# the default umask is set in /etc/profile; for setting the umask
# for ssh logins, install and configure the libpam-umask package.
#umask 022

# Shared environment (Homebrew, PATH, aliases) for bash and zsh alike.
# An interactive bash gets it from .bashrc, sourced below. Every other login
# shell gets it here: .bashrc returns early for non-interactive shells, and
# sh never reads it -- scripts and services would otherwise lack brew.
case "${BASH_VERSION:+bash}:$-" in
    bash:*i*) ;;
    *) [ -r "$HOME/.config/shell/env.sh" ] && . "$HOME/.config/shell/env.sh" ;;
esac

# if running bash
if [ -n "$BASH_VERSION" ]; then
    # include .bashrc if it exists
    if [ -f "$HOME/.bashrc" ]; then
	. "$HOME/.bashrc"
    fi
fi
