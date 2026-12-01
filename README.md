# Linux dotfiles for Arch-based distros

## How to use

Clone this repo to `~/dotfiles` and run `./apply`.

This is an idempotent provisioning script, designed to be run multiple times. Sets up the complete system, prompts for prefs when required.

It ends by cloning `~/projects/knowledge-hub`. For the rest (projects, their services, Claude Code config), start `claude` there and ask it to set up this machine.
