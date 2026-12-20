#!/usr/bin/env bash

[[ $- == *i* ]] || return

for file in environment options commands wireguard tools prompt terminal; do
    source "$HOME/.bashrc.d/$file"
done
