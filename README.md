# Home Manager configuration for WSL2

![Nix](https://img.shields.io/badge/Nix-5277C3?style=for-the-badge&logo=nixos&logoColor=white)
![Home Manager](https://img.shields.io/badge/Home%20Manager-0F4C81?style=for-the-badge&logo=homeadvisor&logoColor=white)
![Flakes](https://img.shields.io/badge/Nix%20Flakes-4C566A?style=for-the-badge&logo=nixos&logoColor=white)
![WSL2](https://img.shields.io/badge/WSL2-4D4D4D?style=for-the-badge&logo=windows11&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)

WSL2 上の Ubuntu/Debian 系ディストリで使う個人用 Home Manager 設定です。Nix flakes と standalone Home Manager を前提に、Nushell、Starship、Git、Podman、開発ツール、modern CLI を宣言的に管理します。

> [!CAUTION]
> 個人環境向けの設定です。`username`、Windows ユーザー名、Git Credential Manager のパスなどは利用環境に合わせて変更してください。

## 構成

```text
.
├── flake.nix      # nixpkgs/home-manager input と Home Manager entrypoint
├── flake.lock     # lock file
├── home.nix       # 実際の Home Manager module
├── fzf-tab.nu     # Nushell の Tab 補完
├── README.md
└── .gitignore
```

`flake.nix` は `home.nix` を読み込む薄い入口です。実際のパッケージ、shell、Git、Starship、Podman、各 CLI の設定は `home.nix` に分離しています。

## 想定環境

- Windows 上の WSL2
- Ubuntu / Debian 系 Linux
- systemd 有効化済み WSL
- Determinate Nix または flakes 対応 Nix
- Home Manager standalone
- Nerd Font 対応ターミナル

## 環境固有の設定

利用前に [flake.nix](./flake.nix) の以下を自分の環境に合わせます。

```nix
username = "example";
homeDirectory = "/home/${username}";

windowsUsername = "aoxor";
windowsHome = "/mnt/c/Users/${windowsUsername}";

zedBin = "${windowsHome}/AppData/Local/Programs/Zed/bin";
vscodeBin = "${windowsHome}/AppData/Local/Programs/Microsoft VS Code/bin";
gcmPath = "${windowsHome}/scoop/apps/git/current/mingw64/bin/git-credential-manager.exe";
```

ARM Windows / Snapdragon 系の WSL では `system = "aarch64-linux";` に変更します。

## 初回セットアップ

WSL 側で systemd が有効になっていることを確認します。

```bash
systemctl list-unit-files --type=service >/dev/null && echo "systemd: OK"
```

Determinate Nix を使う場合のインストール例です。

```bash
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```

インストール直後に `nix` が見えない場合は、現在の shell に Nix 環境を読み込みます。

```bash
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

このリポジトリを `~/.config/home-manager` に配置し、初回だけ `nix run` 経由で Home Manager を適用します。

```bash
cd ~/.config/home-manager
nix run github:nix-community/home-manager/master -- switch --flake .#example
```

以後は `home-manager` コマンドで更新できます。

```bash
home-manager switch --flake ~/.config/home-manager#example
```

## 管理している主なもの

- Shell: Nushell、nufmt
- Prompt: Starship
- Git: delta integration、credential helper、alias
- Editor: Helix（既定、`hx` または `v` で起動）、Vim / Neovim
- Version/environment managers: mise、Pixi、rig、direnv / nix-direnv
- Containers: Podman、podman-compose、lazydocker
- Modern CLI: eza、bat、fd、ripgrep、zoxide、fzf、yazi、btop、tealdeer
- Nix tooling: nil、nixd、nixfmt
- tmux
- Podman Docker 互換 alias / wrapper
- Nix substituter: `rstats-on-nix.cachix.org`

## Shell とプロンプト

適用後、WSL の対話的な Bash ログインと tmux の新しいセッションは Nushell を起動します。既存のシェルでは `exec nu` ですぐに切り替えられます。端末プロファイルで zsh を明示的に起動している場合は、起動コマンドを `~/.nix-profile/bin/nu --login` に変更してください。

| 操作 | 動作 |
| --- | --- |
| `ls` | Nushell のテーブルを返す。例 `ls \| where type == dir` |
| `ll` | Nushell の `ls -al`。隠しファイルを含む詳細をテーブルで表示する |
| `lxl` | eza の詳細表示。隠しファイルと Git の状態を含む |
| `lxa` | eza の通常表示。ディレクトリを先に表示する |
| Tab | fzf でコマンド、オプション、パスを検索。Enter で入力行に挿入し、Esc で取り消す |
| Ctrl+Space | Nushell 標準の補完メニューを開く |
| `z` / `zi` | zoxide でディレクトリへ移動する |
| `y` | Yazi を開き、終了時に選んだディレクトリへ移動する |

Tab の候補は入力位置に応じて変わります。`cd` ではディレクトリ、`git switch` などの外部コマンドでは Carapace の補完候補を表示します。Tab 単独で fzf を開くキー設定は [fzf-tab.nu](./fzf-tab.nu) にあります。

`mise` の候補はインストール済みの mise のコマンド定義から取得します。`mise use ` の後で Tab を押すとツール名、`mise run ` の後では現在のプロジェクトのタスク名を選べます。Ctrl+Space でも同じ候補を表示します。

プロンプトは Starship を使います。

Starship の表示内容:

- 左側: OS アイコン、ユーザー名、カレントディレクトリ、Git branch/status、言語・環境情報
- 環境情報: Python/venv、Pixi、R、Nix shell、Node.js、Bun、Rust、Go、PHP
- 右端: exit status、実行時間、jobs、時刻
- 2 行目は入力記号 `❯` の手前にシェル名を表示します。Nushell はミント色、Bash は琥珀色です。

Nix shell は短く表示します。

```text
 !   # impure
 ✓   # pure
 ?   # unknown
```

アイコン表示には Nerd Font が必要です。

## Git

Git 設定は [home.nix](./home.nix) の `programs.git` で管理しています。Windows 側の Git Credential Manager を WSL から利用するため、`gcmPath` が正しいことを確認してください。

主な alias:

```text
st = status -sb
co = checkout
cb = checkout -b
br = branch
cm = commit -m
lg = log --oneline --graph --decorate --all
```

## Podman

Podman は rootless 前提です。Docker 互換用に以下を設定しています。

- `alias docker=podman`
- `~/.local/bin/docker` wrapper
- user systemd の `podman.socket` / `podman.service`
- `DOCKER_HOST=unix:///run/user/1000/podman/podman.sock`

必要に応じて user id が `1000` であることを確認してください。

```bash
id -u
```

## 日常運用

設定を変更したら適用します。

```bash
cd ~/.config/home-manager
home-manager switch --flake .#example
```

flake input を更新する場合:

```bash
cd ~/.config/home-manager
nix flake update
home-manager switch --flake .#example
```

評価だけ確認する場合:

```bash
nix flake check
```

activation package を build して確認する場合:

```bash
nix build .#homeConfigurations.example.activationPackage --no-link
```

## よくあるトラブル

### `nix: command not found`

Nix daemon の profile を読み込みます。

```bash
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

### Home Manager の branch mismatch

`nixpkgs` は `nixos-unstable`、Home Manager は対応する `master` を使います。`nix flake update` で両方のリビジョンを更新できます。`home.stateVersion` は既存環境との互換性のため `25.11` に設定しています。

### アイコンが文字化けする

ターミナルのフォントを Nerd Font 対応フォントに変更してください。

### Git credential helper が動かない

[flake.nix](./flake.nix) の `windowsUsername` と `gcmPath` が実際の Windows 側パスと一致しているか確認してください。

```bash
ls -l /mnt/c/Users/<WindowsUser>/scoop/apps/git/current/mingw64/bin/git-credential-manager.exe
```

## ライセンス

MIT License

本プロジェクトは Claude Code および Codex の支援を受けて作成されています。
