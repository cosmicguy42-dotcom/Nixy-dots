if status is-interactive
    set -g fish_greeting
    set -gx EDITOR nvim
    set -gx VISUAL nvim
    set -gx CLICOLOR 1
    set -gx LESS -R
    set -gx GCC_COLORS 'error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

    if type -q dircolors
        set -gx LS_COLORS (string replace -r "^LS_COLORS='(.*)';\$" '$1' -- (dircolors -b)[1])
    end

    if type -q bat; and type -q col
        set -gx MANPAGER "sh -c 'col -bx | bat -l man -p'"
        set -gx MANROFFOPT -c
    end

    if type -q starship
        starship init fish | source
    end

    alias c='clear'
    alias nv='nvim'

    alias y='yazi'
    alias t='tmux new-session -A -s main'

    alias f='fastfetch'
    alias fc='clear&&fastfetch'

    alias n='source ~/.config/fish/config.fish'

    alias rebuild='sudo nixos-rebuild switch --flake /etc/nixos'
    alias nixy-rebuild='sudo nixos-rebuild switch --flake /etc/nixos#nixy'
    alias maxy-rebuild='sudo nixos-rebuild switch --flake /etc/nixos#maxy'
    alias package='sudo nvim /etc/nixos/home.nix'

    function nixy --description 'Switch or build the nixy NixOS profile'
        if test (count $argv) -eq 0
            sudo nixos-rebuild switch --flake /etc/nixos#nixy
            return $status
        end
        switch $argv[1]
            case rebuild switch
                sudo nixos-rebuild switch --flake /etc/nixos#nixy $argv[2..-1]
            case dry-build dry-run build repl list-generations build-vm build-vm-with-bootloader build-image
                nixos-rebuild $argv --flake /etc/nixos#nixy
            case eval
                nix eval /etc/nixos#nixosConfigurations.nixy.config.system.build.toplevel.drvPath $argv[2..-1]
            case '-*'
                sudo nixos-rebuild switch --flake /etc/nixos#nixy $argv
            case '*'
                sudo nixos-rebuild $argv --flake /etc/nixos#nixy
        end
    end

    function maxy --description 'Switch or build the maxy NixOS profile'
        if test (count $argv) -eq 0
            sudo nixos-rebuild switch --flake /etc/nixos#maxy
            return $status
        end
        switch $argv[1]
            case rebuild switch
                sudo nixos-rebuild switch --flake /etc/nixos#maxy $argv[2..-1]
            case dry-build dry-run build repl list-generations build-vm build-vm-with-bootloader build-image
                nixos-rebuild $argv --flake /etc/nixos#maxy
            case eval
                nix eval /etc/nixos#nixosConfigurations.maxy.config.system.build.toplevel.drvPath $argv[2..-1]
            case '-*'
                sudo nixos-rebuild switch --flake /etc/nixos#maxy $argv
            case '*'
                sudo nixos-rebuild $argv --flake /etc/nixos#maxy
        end
    end

    alias cr='cargo run'
    alias cc='cargo check'

    alias agy='agy --dangerously-skip-permissions'

    alias network='nmtui'

    alias rust="cd ~/dev/Rust-Code/"
    alias cwm="cd ~/.config/chadwm/"

    alias ls='ls -l --color=auto'
    alias la='ls -la --color=auto'
    alias grep='grep --color=auto'

    if string match -q 'st*' "$TERM"; and not set -q TMUX; and type -q fastfetch
        fastfetch
    end
end

# opencode
fish_add_path $HOME/.opencode/bin
