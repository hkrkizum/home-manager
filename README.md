# Home Manager configuration for WSL2

![Nix](https://img.shields.io/badge/Nix-5277C3?style=for-the-badge&logo=nixos&logoColor=white)
![Home Manager](https://img.shields.io/badge/Home%20Manager-0F4C81?style=for-the-badge&logo=homeadvisor&logoColor=white)
![Flakes](https://img.shields.io/badge/Nix%20Flakes-4C566A?style=for-the-badge&logo=nixos&logoColor=white)
![WSL2](https://img.shields.io/badge/WSL2-4D4D4D?style=for-the-badge&logo=windows11&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)

WSL2 上の Ubuntu や Debian 系 Linux で使う個人用の Home Manager 設定である。Nix flakes とスタンドアロン版の Home Manager を使い、Nushell、Starship、Git、Podman、開発ツール、各種 CLI ツールを宣言的に管理する。

> [!CAUTION]
> 利用前に [home.nix](./home.nix) の `programs.git` を編集し、Git のユーザー名とメールアドレスを自分のものに変更すること。

## 構成

```text
.
├── flake.nix      # nixpkgs と Home Manager の参照先、読み込むモジュール
├── flake.lock     # flake の依存関係を固定するロックファイル
├── home.nix       # Home Manager の設定を記述するモジュール
├── fzf-tab.nu     # Nushell の Tab 補完
├── mise.toml      # 設定の適用、更新、検証、ビルドを行う mise タスク
├── scripts/
│   └── menu.nu    # mise タスクの選択メニュー
├── README.md
└── .gitignore
```

`flake.nix` は `home.nix` を読み込む。インストールするパッケージの一覧と、シェル、Git、Starship、Podman、各種 CLI ツールの設定は `home.nix` にまとめている。

## 想定環境

- Windows 上の WSL2
- Ubuntu または Debian 系の Linux
- systemd が有効な WSL
- Determinate Nix または flakes に対応した Nix
- スタンドアロン版の Home Manager
- Nerd Font に対応したターミナル

## 環境固有の設定

[flake.nix](./flake.nix) は WSL の環境変数 `USER` からユーザー名を取得し、ホームディレクトリを `/home/<ユーザー名>` に設定する。flake の評価時に環境変数を読み取るには `--impure` が必要だ。mise のタスクにはこのオプションを指定してある。

Snapdragon 搭載機などで ARM 版 Windows の WSL を使う場合は、`system = "aarch64-linux";` に変更する。

## 初回セットアップ

WSL で systemd が有効になっていることを確認する。

```bash
systemctl list-unit-files --type=service >/dev/null && echo "systemd: OK"
```

以下は Determinate Nix のインストール例である。

```bash
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```

インストール直後に `nix` コマンドが見つからない場合は、現在のシェルに Nix の環境設定を読み込む。

```bash
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

このリポジトリを `~/.config/home-manager` に配置し、初回だけ `nix run` で Home Manager の設定を適用する。

```bash
cd ~/.config/home-manager
nix run github:nix-community/home-manager/master -- switch --flake ".#$USER" --impure
```

2 回目以降は [mise のタスク](#日常運用) で設定を適用できる。`-C` でリポジトリの場所を指定すれば、どのディレクトリからでも実行できる。

```bash
mise -C ~/.config/home-manager run switch
```

## 主なツールと設定

| 用途 | ツールと設定 |
| --- | --- |
| シェル | Nushell、nufmt |
| プロンプト | Starship |
| Git | delta との連携、エイリアス |
| エディター | Helix（既定。`hx` または `v` で起動）、Vim、Neovim |
| バージョンと環境の管理 | mise、Pixi、rig、direnv、nix-direnv |
| コンテナ | Podman、podman-compose、lazydocker |
| CLI ツール | eza、bat、fd、ripgrep、zoxide、fzf、yazi、btop、tealdeer |
| Nix の開発ツール | nil、nixd、nixfmt |
| tmux | 新しいセッションで Nushell を起動する |
| Docker との互換性 | Podman を呼び出すエイリアスとラッパー |
| Nix の substituter | `rstats-on-nix.cachix.org` |

## プロジェクトごとの開発環境

GNU Make や Rust の開発ツール（rustc、Cargo、rustfmt、Clippy、rust-analyzer）は、必要なプロジェクトの `flake.nix` や `mise.toml` で管理する。Nix の開発環境を使う場合は、プロジェクトの `.envrc` に `use flake` と記述し、内容を確認してから `direnv allow` を実行すると、ディレクトリに入るたびに環境が切り替わる。

## R のバージョン管理

Home Manager で [r-lib/rig](https://github.com/r-lib/rig) の公式 Linux 版を導入する。R 本体は別途管理する。`rig list` でインストール済みの R を確認し、`rig default` で既定のバージョンを確認できる。

## シェルとプロンプト

設定の適用後に WSL で Bash を対話型のログインシェルとして起動すると、Nushell に切り替わる。tmux の新しいセッションでも Nushell が起動する。すでに開いているシェルでは `exec nu` ですぐに切り替えられる。

端末のプロファイルで zsh を明示的に起動している場合は、起動コマンドを `~/.nix-profile/bin/nu --login` に変更する。

| 操作 | 動作 |
| --- | --- |
| `ls` | Nushell のテーブルを返す。`ls \| where type == dir` でディレクトリだけを表示できる |
| `ll` | Nushell の `ls -al` でファイルの詳細をテーブルに表示する。隠しファイルも含む |
| `lxl` | eza でファイルの詳細と Git の状態を表示する。隠しファイルも含む |
| `lxa` | eza の通常表示でディレクトリを先に並べる |
| `bat` / `cat` / `batcat` | 長いファイルもそのまま端末に表示する。`bat --paging=always` で内蔵ページャーを使える |
| Tab | fzf でコマンド、オプション、パスを検索する。Enter で選んだ候補を入力行に挿入し、Esc で取り消す |
| Ctrl+Space | Nushell 標準の補完メニューを開く |
| `z` / `zi` | zoxide で目的のディレクトリに移動する |
| `y` | Yazi を開き、終了時に選んだディレクトリに移動する |

### コマンド補完

[Nushell の外部補完](https://www.nushell.sh/book/custom_completions.html#external-completions) に [Carapace](https://github.com/carapace-sh/carapace-bin) を使う。Ctrl+Space で標準メニューを開くと、入力に合う候補と説明を確認できる。Tab では [fzf-tab.nu](./fzf-tab.nu) が入力中の単語を fzf の検索欄に渡す。例えば `git swh` の後に Tab を押すと、`switch` をあいまい検索できる。

| 入力例 | 補完候補 |
| --- | --- |
| `git` の後に空白 | サブコマンドと説明 |
| `git switch` の後に空白 | リポジトリのブランチ |
| `git commit --` | コミット時のオプション |
| `rig run --r` | `--r-version`、`--rscript` など。Carapace 経由で rig 付属の Bash 補完を使う |
| `cd` の後に空白 | ディレクトリのみ |
| `ls --` | Nushell 組み込みコマンドのオプション |

Carapace が候補を返さない場合は Nushell のパス補完に戻る。外部コマンドの引数で `**` に続けて Tab を押すと、fzf 付属の補完が起動する。

`mise` の補完にはインストール済みの mise のコマンド定義を使う。`mise use` の後に空白を入れて Tab を押すとツール名を選べる。`mise run` の後に同じ操作をすると、現在のプロジェクトのタスク名を選べる。Ctrl+Space でも同じ候補が表示される。

### プロンプト

Starship のプロンプトは 2 行構成である。

- 1 行目の左側には OS のアイコン、ユーザー名、カレントディレクトリ、Git のブランチ名と状態、言語や開発環境の情報を表示する。
- 表示対象は Python と venv、Pixi、R、Nix shell、Node.js、Bun、Rust、Go、PHP である。
- 1 行目の右端には終了ステータス、実行時間、ジョブ数、シェル名、時刻を表示する。シェル名は Nushell ならミント色、Bash なら琥珀色だ。
- 2 行目には入力記号 `❯` だけを表示する。

Nix shell の状態は次の記号で示す。

```text
 !   # impure
 ✓   # pure
 ?   # unknown
```

アイコンの表示には Nerd Font が必要だ。

## Git

Git の設定は [home.nix](./home.nix) の `programs.git` で管理する。主なエイリアスは次のとおりだ。

```text
st = status -sb
co = checkout
cb = checkout -b
br = branch
cm = commit -m
lg = log --oneline --graph --decorate --all
```

GitHub と Gist の HTTPS 認証には `programs.gh` で設定した GitHub CLI を使う。
設定の適用後に `gh auth status` で確認し、未ログインなら `gh auth login --hostname github.com --web` でログインする。
Git の認証連携は Home Manager が設定するため、`gh auth setup-git` は不要だ。
認証トークンは GitHub CLI に管理させ、`home.nix` には書かない。

既存の `~/.gitconfig` に同じ設定がある場合は、必要な設定を `home.nix` に移してから重複を取り除く。
初回適用時に `~/.config/gh/config.yml` が既にある場合は、事前にバックアップして移動する。

## Podman

Podman はルートレスモードでの利用を前提とする。Docker との互換性を保つために次の設定を使う。

- `alias docker=podman`
- Podman を呼び出すラッパー `~/.local/bin/docker`
- systemd のユーザーユニット `podman.socket` と `podman.service`
- `DOCKER_HOST=unix:///run/user/1000/podman/podman.sock`

`DOCKER_HOST` のパスに含まれる `1000` はユーザー ID である。必要に応じて次のコマンドで自分のユーザー ID が `1000` かどうかを確認する。

```bash
id -u
```

## 日常運用

リポジトリのルートで `mise run` を実行すると、[タスク選択メニュー](./scripts/menu.nu) が開く。[mise.toml](./mise.toml) で、このリポジトリのタスクの既定シェルを Nushell に設定している。

```bash
cd ~/.config/home-manager
mise run
```

「Check and Build」または「Apply and Update」から ↑ / ↓ または `k` / `j` で選び、Enter で実行する。`/` でタスク名を検索でき、Esc または `q` でメニューを閉じる。端末が狭い場合は最初から検索リストが開く。非対話環境では一覧だけを表示する。

タスク名を指定すると直接実行できる。

| タスク | 用途 | 実行内容（Nushell） |
| --- | --- | --- |
| `mise run switch` | 設定の変更を適用する | `home-manager switch --flake $".#($env.USER)" --impure` |
| `mise run update` | nixpkgs と Home Manager を更新して設定を適用する | `nix flake update` が成功したら `switch` タスクを実行する |
| `mise run check` | flake を検証する | `nix flake check --impure` |
| `mise run build` | 設定を適用せずにビルドする | `home-manager build --flake $".#($env.USER)" --impure --no-out-link` |

`home.nix` を編集したときは `mise run switch` を使う。nixpkgs と Home Manager も更新したい場合は `mise run update` を実行する。このとき `flake.lock` も更新される。

## よくあるトラブル

### `nix: command not found`

次のコマンドで Nix デーモンのプロファイルを読み込む。

```bash
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

### Home Manager と nixpkgs のブランチが対応していない

`nixpkgs` には `nixos-unstable`、Home Manager にはこれに対応する `master` を使う。`nix flake update` で両方のリビジョンを更新できる。既存の環境との互換性を保つため、`home.stateVersion` は `25.11` に設定している。

### アイコンが文字化けする

ターミナルで使うフォントを Nerd Font 対応のものに変更する。

## ライセンス

MIT License

このプロジェクトは Claude Code と Codex の支援を受けて作成された。
