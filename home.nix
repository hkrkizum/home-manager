{
  config,
  lib,
  pkgs,
  username,
  homeDirectory,
  toolBin,
  ...
}:

let
  editor = "hx";
  # pkgs.rig は同名の Random Identity Generator。
  rRig =
    let
      version = "0.11.1";
      arch = pkgs.stdenv.hostPlatform.uname.processor;
      hashes = {
        x86_64 = "sha256-dXtbeIawmoqX81q25xVGtoBE0yP/vKporcvoGECa8VY=";
        aarch64 = "sha256-K3lohbwDmK53APjJWEeoVeKcNZdp8x4Zk1aSdDFvtQg=";
      };
    in
    pkgs.stdenvNoCC.mkDerivation {
      pname = "r-rig";
      inherit version;
      src = pkgs.fetchurl {
        url = "https://github.com/r-lib/rig/releases/download/v${version}/rig-linux-${arch}-${version}.tar.gz";
        hash = hashes.${arch};
      };
      sourceRoot = ".";
      dontFixup = true;
      installPhase = ''
        mkdir -p "$out"
        cp -r bin share "$out/"
      '';
    };
  miseUsageSpec = pkgs.runCommand "mise.usage" { } ''
    ${lib.getExe config.programs.mise.package} usage > "$out"
  '';
  shellVariables = {
    BAT_PAGER = "builtin";
    EDITOR = editor;
    VISUAL = editor;
    PAGER = "bat";
    PNPM_HOME = "${homeDirectory}/.local/share/pnpm";
    DOCKER_HOST = "unix:///run/user/1000/podman/podman.sock";
  };
in
{
  home.username = username;
  home.homeDirectory = homeDirectory;
  home.stateVersion = "25.11";

  programs.home-manager.enable = true;

  # ----------------------------
  # 基本パッケージ
  # ----------------------------
  home.packages = with pkgs; [
    vim
    curl
    wget
    unzip
    zip
    jq
    nufmt
    tree
    dust
    procs
    btop

    # nix
    nil
    nixd
    nixfmt

    # version / environment managers
    pixi
    rRig

    # containers
    podman
    podman-compose
    lazydocker

    # Git
    lazygit

    # Network tools
    bind

    # build tools
    gnumake
    gnutar

    # Rust
    rustc
    cargo
    rustfmt
    clippy
    rust-analyzer
  ];

  # ----------------------------
  # Git
  # ----------------------------
  programs.git = {
    enable = true;

    settings = {
      user.name = "Home Manager Config Author";
      user.email = "author@example.invalid";

      init.defaultBranch = "main";
      pull.rebase = false;
      pull.ff = true;
      merge.ff = false;
      push.autoSetupRemote = true;
      core.editor = editor;
      color.ui = true;

      alias = {
        st = "status -sb";
        co = "checkout";
        cb = "checkout -b";
        br = "branch";
        cm = "commit -m";
        lg = "log --oneline --graph --decorate --all";
      };
    };
  };

  programs.gh = {
    enable = true;
    gitCredentialHelper.enable = true;
    settings = {
      git_protocol = "https";
      aliases.co = "pr checkout";
    };
  };

  programs.delta = {
    enable = true;
    enableGitIntegration = true;
    options = {
      navigate = true;
      side-by-side = true;
    };
  };

  # ----------------------------
  # Nushell
  # ----------------------------
  # standalone Home Manager on WSL: Bash reads the login environment before starting Nu.
  home.file.".bash_profile".text = ''
    if [[ -r ~/.bash_login ]]; then
      . ~/.bash_login
    elif [[ -r ~/.profile ]]; then
      . ~/.profile
    fi
    if [[ $- == *i* && -t 0 && -z ''${BASH_EXECUTION_STRING+x} ]]; then
      . "${config.home.sessionVariablesPackage}/etc/profile.d/hm-session-vars.sh"
      exec "${lib.getExe config.programs.nushell.package}" --login
    fi
  '';

  programs.nushell = {
    enable = true;
    loadSessionVariables = false; # extraEnv sets the session variables and PATH below.
    settings = {
      show_banner = false;
      # Tab で入力前のコマンド一覧を取得するときも PATH の後方を候補に含める。
      completions.external = {
        enable = true;
        max_results = 10000;
      };
      history = {
        file_format = "sqlite";
        max_size = 10000;
        sync_on_enter = true;
      };
    };

    extraEnv = ''
      load-env ${lib.hm.nushell.toNushell { } shellVariables}
      $env.PATH = ($env.PATH | split row (char esep) | append ${
        lib.hm.nushell.toNushell { } (
          config.home.sessionPath
          ++ [
            "${config.home.profileDirectory}/bin"
            "/nix/var/nix/profiles/default/bin"
          ]
        )
      } | uniq)
    '';
    # Home Manager が登録した Carapace を使い、mise だけ usage に任せる。
    extraConfig = lib.mkOrder 1100 ''
      let carapace = $env.config.completions.external.completer
      $env.config.completions.external.completer = {|place|
        if $place.command.0 == 'mise' {
          let result = (^${lib.getExe pkgs.usage} complete-word --shell nu --file ${miseUsageSpec} -- ...$place.command | complete)
          $result.stdout | lines | split column --number 2 (char tab) value description
          | update value {|row|
            let word = $row.value
            let quoted = if $word =~ '[^\w@%+=:,./~-]' { $word | to nuon } else { $word }
            if $word =~ '[/@=]$' { $quoted } else { $quoted + ' ' }
          }
        } else {
          let candidates = (do $carapace $place)
          # null なら Nushell がパス補完を行う。
          if ($candidates | is-not-empty) { $candidates }
        }
      }

      source ${config.programs.fzf.package}/share/fzf/key-bindings.nu
      # 対話型の外部補完は ** のときだけ有効にする。
      def fzf-trigger [place] {
        source ${config.programs.fzf.package}/share/fzf/completion.nu
        do $env.config.completions.external.completer $place
      }
      source ${./fzf-tab.nu}
    '';

    shellAliases = {
      ll = "ls -al";
      lxl = "^eza -al --group-directories-first --icons=auto --git";
      lxa = "^eza --group-directories-first --icons=auto";
      lt = "^eza --tree --level=2 --icons=auto";
      cat = "^bat";
      batcat = "^bat";
      grep = "^rg";
      v = "^${editor}";
      dc = "^podman compose";
      d = "^podman";
      docker = "^podman";
      lg = "^lazygit";
    };
  };

  # Interactive Bash opened from Nu reads .bashrc; login Bash starts Nu via .bash_profile.
  home.file.".bashrc".text = ''
    if [[ $- == *i* && $TERM != dumb ]]; then
      eval "$(${lib.getExe config.programs.starship.package} init bash --print-full-init)"
    fi
  '';

  programs.starship = {
    enable = true;
    enableNushellIntegration = true;
    settings = {
      add_newline = false;
      command_timeout = 1000;
      format = pkgs.lib.concatStrings [
        "[░▒▓](#a3aed2)"
        "$os"
        "$username"
        "[](bg:#769ff0 fg:#a3aed2)"
        "$directory"
        "[](fg:#769ff0 bg:#394260)"
        "$git_branch"
        "$git_status"
        "[](fg:#394260 bg:#212736)"
        "$python"
        "$pixi"
        "$rlang"
        "$nix_shell"
        "$nodejs"
        "$bun"
        "$rust"
        "$golang"
        "$php"
        "[ ](fg:#212736)"
        "$fill"
        "$status"
        "$cmd_duration"
        "$jobs"
        "$shell"
        "$time"
        "\n$character"
      ];

      shell = {
        disabled = false;
        format = "[](fg:#394260)[$indicator]($style)[](fg:#394260) ";
        style = "bold fg:#94e2d5 bg:#394260";
        nu_indicator = "Nushell";
        bash_indicator = "[Bash](bold fg:#f9cb93 bg:#394260)";
        fish_indicator = "fish";
      };

      character = {
        success_symbol = "[❯](bold green)";
        error_symbol = "[❯](bold red)";
      };

      fill = {
        symbol = " ";
      };

      os = {
        disabled = false;
        format = "[ $symbol]($style)";
        style = "bg:#a3aed2 fg:#090c0c";
        symbols = {
          Windows = "";
          Linux = "󰌽";
          Ubuntu = "󰕈";
          Debian = "󰣚";
          NixOS = "󱄅";
          Macos = "󰀵";
          Unknown = "󰈔";
        };
      };

      username = {
        show_always = true;
        style_user = "bg:#a3aed2 fg:#090c0c";
        style_root = "bg:#a3aed2 fg:#ff5555";
        format = "[ $user ]($style)";
      };

      directory = {
        format = "[ $path ]($style)";
        style = "bg:#769ff0 fg:#e3e5e5";
        truncation_length = 3;
        truncate_to_repo = false;
      };

      git_branch = {
        symbol = "";
        style = "bg:#394260";
        format = "[[ $symbol $branch ](fg:#769ff0 bg:#394260)]($style)";
      };

      git_status = {
        style = "bg:#394260 fg:#769ff0";
        format = "[$all_status$ahead_behind ]($style)";
      };

      python = {
        symbol = "";
        style = "bg:#212736";
        format = "[[ $symbol $version( ($virtualenv)) ](fg:#769ff0 bg:#212736)]($style)";
      };

      pixi = {
        symbol = "󰏗";
        style = "bg:#212736";
        format = "[[ $symbol $version( ($environment)) ](fg:#769ff0 bg:#212736)]($style)";
      };

      rlang = {
        symbol = "󰟔";
        style = "bg:#212736";
        format = "[[ $symbol $version ](fg:#769ff0 bg:#212736)]($style)";
      };

      nix_shell = {
        symbol = "";
        style = "bg:#212736";
        format = "[[ $symbol $state ](fg:#769ff0 bg:#212736)]($style)";
        heuristic = true;
        impure_msg = "!";
        pure_msg = "✓";
        unknown_msg = "?";
      };

      nodejs = {
        symbol = "";
        style = "bg:#212736";
        format = "[[ $symbol ($version) ](fg:#769ff0 bg:#212736)]($style)";
      };

      bun = {
        symbol = "";
        style = "bg:#212736";
        format = "[[ $symbol ($version) ](fg:#769ff0 bg:#212736)]($style)";
      };

      rust = {
        symbol = "";
        style = "bg:#212736";
        format = "[[ $symbol ($version) ](fg:#769ff0 bg:#212736)]($style)";
      };

      golang = {
        symbol = "";
        style = "bg:#212736";
        format = "[[ $symbol ($version) ](fg:#769ff0 bg:#212736)]($style)";
      };

      php = {
        symbol = "";
        style = "bg:#212736";
        format = "[[ $symbol ($version) ](fg:#769ff0 bg:#212736)]($style)";
      };

      status = {
        disabled = false;
        symbol = "x";
        format = "[$symbol$status]($style) ";
      };

      cmd_duration = {
        min_time = 1000;
        format = "[$duration]($style) ";
      };

      jobs = {
        symbol = "jobs:";
        format = "[$symbol$number]($style) ";
      };

      time = {
        disabled = false;
        style = "bg:#1d2230";
        format = "[[  $time ](fg:#a0a9cb bg:#1d2230)]($style)";
        time_format = "%H:%M:%S";
      };
    };
  };

  # ----------------------------
  # Podman (rootless) config files
  # ----------------------------
  xdg.configFile."containers/registries.conf".text = ''
    [registries.search]
    registries = ['docker.io']
  '';

  xdg.configFile."containers/policy.json".text = builtins.toJSON {
    default = [ { type = "insecureAcceptAnything"; } ];
  };

  xdg.configFile."containers/storage.conf".text = ''
    [storage]
    driver = "overlay"
  '';

  # ----------------------------
  # Modern CLI tools
  # ----------------------------
  programs.eza = {
    enable = true;
    enableNushellIntegration = false; # Nu の ls は構造化されたテーブルを返す。
  };

  programs.zoxide = {
    enable = true;
    enableNushellIntegration = true;
  };

  programs.fzf = {
    enable = true;
    enableNushellIntegration = false; # 上でキーバインドと ** 補完を分けて読み込む。
  };
  programs.carapace = {
    enable = true;
    enableNushellIntegration = true;
  };

  # Carapace に定義がない rig は同梱の Bash 補完を使う。
  xdg.configFile."carapace/specs/rig.yaml".text = ''
    name: rig
    parsing: disabled
    completion:
      positionalany: ['$carapace.bridge.Bash(["rig"])']
  '';
  xdg.dataFile."bash-completion/completions/rig.bash".text = ''
    source ${rRig}/share/bash-completion/completions/rig.bash
    # Carapace の Bash ブリッジは補完関数の第 1 引数を省略する。
    _carapace_rig() { _rig rig; }
    complete -F _carapace_rig -o nosort -o bashdefault -o default rig
  '';

  programs.bat = {
    enable = true;
    config = {
      paging = "never";
      pager = shellVariables.BAT_PAGER;
    };
  };

  programs.fd = {
    enable = true;
  };

  programs.ripgrep = {
    enable = true;
  };

  programs.tmux = {
    enable = true;
    shell = "${config.home.profileDirectory}/bin/nu";
    mouse = true;
    terminal = "tmux-256color";
    historyLimit = 10000;
    keyMode = "vi";
    baseIndex = 0;
    escapeTime = 0;
    extraConfig = ''
      # ペイン番号も1から
      set -g pane-base-index 0

      # ステータスバー
      set -g status-position bottom
      set -g status-style "bg=colour235,fg=colour246"

      # マウスでペインサイズ変更・選択を有効化
      set -g mouse on
    '';
  };

  programs.yazi = {
    enable = true;
    enableNushellIntegration = true;
    shellWrapperName = "y";
    settings = {
      mgr = {
        show_hidden = true;
      };
    };
    # You can omit this if you use overlays
    # package = yazi.packages.${system}.default.override {
    #   _7zz = pkgs._7zz-rar; # Support for RAR extraction
    # };
  };

  programs.btop.enable = true;
  programs.tealdeer.enable = true;

  programs.direnv = {
    enable = true;
    enableNushellIntegration = true;
    nix-direnv.enable = true;
    config.global.hide_env_diff = true;
  };

  programs.mise = {
    enable = true;
    enableNushellIntegration = true;
  };

  programs.helix.enable = true;

  programs.neovim = {
    enable = true;
    sideloadInitLua = true; # LazyVim uses its own ~/.config/nvim/init.lua.
    withPython3 = true;
    withRuby = true;
    # defaultEditor = true;
    viAlias = true;
    vimAlias = true;
    vimdiffAlias = true;
    # extraPackages = with pkgs; [
    #   lua-language-server
    #   nodePackages.typescript-language-server
    #   bash-language-server
    #   vim-language-server
    #   emmet-language-server
    #   gopls
    #   nil
    #   pyright
    #   stylua
    #   nixfmt-rfc-style
    #   skkDictionaries.l
    # ];
    plugins = with pkgs.vimPlugins; [ lazy-nvim ];
  };

  # ----------------------------
  # LazyGit のカスタムコマンドで Claude Code を呼び出すための設定
  # ----------------------------
  # ラッパースクリプトを配置
  # home.file.".local/bin/claude-commit" = {
  #   executable = true;
  #   text = ''
  #     #!/bin/bash
  #     set -euo pipefail

  #     # Nix環境のPATHを読み込む
  #     if [ -e "$HOME/.nix-profile/etc/profile.d/nix.sh" ]; then
  #       . "$HOME/.nix-profile/etc/profile.d/nix.sh"
  #     fi
  #     export PATH="$HOME/.nix-profile/bin:$HOME/.npm-global/bin:$HOME/.local/bin:$PATH"

  #     if git diff --cached --quiet; then
  #       echo "ステージされた変更がありません"
  #       sleep 1
  #       exit 1
  #     fi

  #     DIFF_FILE=$(mktemp /tmp/claude-commit-diff.XXXXXX)
  #     git diff --cached > "$DIFF_FILE"
  #     STAT=$(git diff --cached --stat)

  #     claude \
  #       --system-prompt "あなたはGitコミットメッセージの作成を支援するアシスタントです。
  #     ユーザーとの対話を通じて適切なコミットメッセージを作成してください。
  #     Conventional Commits形式を使い、ユーザーが承認したら最終メッセージを /tmp/claude-commit-msg.txt に書き出してください。" \
  #       -p "以下のGit差分に対するコミットメッセージを一緒に考えましょう。

  #     ### 変更の統計:
  #     $STAT

  #     ### 差分の内容:
  #     $(cat "$DIFF_FILE")

  #     まず差分を分析して、コミットメッセージの候補を提案してください。"

  #     rm -f "$DIFF_FILE"

  #     if [ -f /tmp/claude-commit-msg.txt ]; then
  #       MSG=$(cat /tmp/claude-commit-msg.txt)
  #       rm -f /tmp/claude-commit-msg.txt
  #       if [ -n "$MSG" ]; then
  #         echo ""
  #         echo "━━━ 以下のメッセージでコミットします ━━━"
  #         echo "$MSG"
  #         echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  #         read -rp "実行しますか? [Y/n] " confirm
  #         confirm=''${confirm:-Y}
  #         if [[ "$confirm" =~ ^[Yy]$ ]]; then
  #           git commit -m "$MSG"
  #           echo "コミット完了!"
  #         else
  #           echo "キャンセルしました"
  #         fi
  #       fi
  #     else
  #       echo "コミットメッセージが生成されませんでした"
  #     fi
  #     sleep 1
  #   '';
  # };

  # # lazygit設定
  # xdg.configFile."lazygit/config.yml".text = ''
  #   customCommands:
  #     - description: "commit with Claude"
  #       key: "C"
  #       command: "claude-commit"
  #       context: "files"
  #       output: terminal
  # '';

  # ----------------------------
  # Podman → Docker 互換設定
  # ----------------------------
  # ソケットアクティベーション: 接続時に自動で Podman API 起動
  systemd.user.sockets.podman = {
    Unit = {
      Description = "Podman API Socket";
    };
    Socket = {
      ListenStream = "%t/podman/podman.sock";
      SocketMode = "0660";
    };
    Install = {
      WantedBy = [ "sockets.target" ];
    };
  };

  systemd.user.services.podman = {
    Unit = {
      Description = "Podman API Service";
      Requires = "podman.socket";
      After = "podman.socket";
    };
    Service = {
      Type = "exec";
      ExecStart = "${pkgs.podman}/bin/podman system service";
    };
  };

  # エイリアスが効かない環境用の docker ラッパー
  home.file.".local/bin/docker" = {
    executable = true;
    text = ''
      #!/bin/sh
      exec podman "$@"
    '';
  };

  # ----------------------------
  # Nix substituters
  # ----------------------------
  xdg.configFile."nix/nix.conf".text = ''
    extra-substituters = https://rstats-on-nix.cachix.org
    extra-trusted-public-keys = rstats-on-nix.cachix.org-1:vdiiVgocg6WeJrODIqdprZRUrhi1JzhBnXv7aWI6+F0=
  '';

  # ----------------------------
  # Environment variables
  # ----------------------------
  home.sessionVariables = shellVariables;

  home.sessionPath = [
    "${homeDirectory}/.cargo/bin"
    "${homeDirectory}/.pixi/bin"
    toolBin
    shellVariables.PNPM_HOME
  ];
}
