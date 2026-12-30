# Home Manager configuration for WSL2

![Nix](https://img.shields.io/badge/Nix-5277C3?style=for-the-badge&logo=nixos&logoColor=white)
![Home Manager](https://img.shields.io/badge/Home%20Manager-0F4C81?style=for-the-badge&logo=homeadvisor&logoColor=white)
![Flakes](https://img.shields.io/badge/Nix%20Flakes-4C566A?style=for-the-badge&logo=nixos&logoColor=white)
![WSL2](https://img.shields.io/badge/WSL2-4D4D4D?style=for-the-badge&logo=windows11&logoColor=white)
![Ubuntu](https://img.shields.io/badge/Ubuntu-E95420?style=for-the-badge&logo=ubuntu&logoColor=white)

WSL2 上の Ubuntu や Debian 系 Linux で使う個人用の Home Manager 設定である。Nix flakes とスタンドアロン版の Home Manager を使い、Nushell、Starship、Git、Podman、開発ツール、各種 CLI ツールを宣言的に管理する。

> [!NOTE]
> 別の PC や WSL ユーザーで使うときは、適用前に [環境固有の設定](#環境固有の設定) と [Git の氏名・メールアドレス](#git) を確認する。

## 構成

```text
.
├── flake.nix                # nixpkgs と Home Manager の参照先、読み込むモジュール
├── flake.lock               # flake の依存関係を固定するロックファイル
├── home.nix                 # Home Manager の設定を記述するモジュール
├── fzf-tab.nu               # Nushell の Tab 補完
├── mise.toml                # 設定の適用、更新、検証、ビルドを行う mise タスク
├── mise.local.toml.example  # Git の氏名とメールアドレスを指定するためのひな形
├── scripts/
│   └── menu.nu              # mise タスクの選択メニュー
├── LICENSE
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

WSL 内で、設定を適用するユーザーとして次の項目を確認する。確認コマンドは Bash 用。

| 項目 | 確認コマンド | 設定と変更箇所 |
| --- | --- | --- |
| CPU | `uname -m` | [flake.nix](./flake.nix) の `system` は `x86_64-linux`。結果が `aarch64` なら `aarch64-linux` に変更する。[home.nix](./home.nix) で rig のハッシュを定義しているのはこの 2 種類のみ |
| ログイン名 | `id -un` と `echo "$USER"` | `flake.nix` は `USER` を Home Manager の構成名とユーザー名に使う。両方の結果が一致することを確認する |
| ホームディレクトリ | `echo "$HOME"` | `flake.nix` の `homeDirectory` は `/home/${username}`。実際のパスが異なる場合はこの値を変更する |
| Podman のソケット | `id -u` と `echo "$XDG_RUNTIME_DIR"` | `home.nix` の `DOCKER_HOST` は UID `1000` を想定。異なる場合は [Podman](#podman) を参照 |

flake の評価時に `USER` や Git 用の環境変数を読み取るには `--impure` が必要だ。mise のタスクにはこのオプションを指定してある。

Home Manager は `~/.bash_profile`、`~/.bashrc`、`~/.config/git/config`、`~/.config/gh/config.yml`、`~/.config/nix/nix.conf`、`~/.local/bin/docker` などを管理する。初回適用前に既存ファイルの内容を確認し、競合するファイルはバックアップして移動する。

## 初回セットアップ

WSL で systemd のユーザーマネージャーに接続できることを確認する。次のコマンドでバージョンが表示されればよい。

```bash
systemctl --user show --property=Version --value
```

以下は Determinate Nix のインストール例である。

```bash
curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install
```

インストール直後に `nix` コマンドが見つからない場合は、現在のシェルに Nix の環境設定を読み込む。

```bash
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
```

このリポジトリを `~/.config/home-manager` に配置し、初回だけ `nix run` で Home Manager の設定を適用する。Git の氏名とメールアドレスは自分のものに置き換える。`~/.gitconfig` などで設定済みなら `export` の 2 行は省略できる。

```bash
cd ~/.config/home-manager
export GIT_USER_NAME='山田 太郎'
export GIT_USER_EMAIL='taro@example.com'
nix run github:nix-community/home-manager/master -- switch --flake ".#$USER" --impure
```

2 回目以降は [mise のタスク](#日常運用) で設定を適用できる。初回に指定した Git の氏名とメールアドレスを引き続き使う場合は、先に [mise.local.toml を作成する](#氏名とメールアドレス)。`-C` でリポジトリの場所を指定すれば、どのディレクトリからでも実行できる。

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

`home.nix` の `extra-trusted-public-keys` は上記の Cachix キャッシュの署名を検証する公開鍵である。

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

### 氏名とメールアドレス

[home.nix](./home.nix) の `programs.git` は、設定を適用するたびに `GIT_USER_NAME` を `user.name`、`GIT_USER_EMAIL` を `user.email` に反映する。未設定または空文字の項目は Home Manager の Git 設定から外れるため、`~/.gitconfig` などの設定が使われる。

`mise run switch` や `mise run update` で毎回同じ値を使うには、リポジトリのルートで [mise.local.toml.example](./mise.local.toml.example) をコピーする。`cp -n` は既存のファイルを上書きしない。

```nu
cp -n mise.local.toml.example mise.local.toml
chmod 600 mise.local.toml
hx mise.local.toml
```

コピー先の `mise.local.toml` で `GIT_USER_NAME` と `GIT_USER_EMAIL` の空欄に自分の値を入力し、保存してから `mise run switch` を実行する。

`~/.gitconfig` に同じ項目がある場合は、そちらが優先される。コミット先のリポジトリで次のコマンドを実行すると、設定元と実際に使われる作成者・コミッターの情報を確認できる。

```bash
git config --show-origin --get user.name
git config --show-origin --get user.email
git var GIT_AUTHOR_IDENT
git var GIT_COMMITTER_IDENT
```

### 個人情報の扱い

- `mise.local.toml` は `.gitignore` で除外している。環境変数で指定した氏名とメールアドレスは生成される Git 設定と Nix ストアに含まれる。Nix ストアに含めたくない場合は両変数を設定せず、`~/.gitconfig` で管理する。
- コミットには作成者とコミッターの氏名・メールアドレスが記録される。公開用の名義を使う場合は、コミット前に対象リポジトリで `git config --local user.name` と `git config --local user.email` に値を指定する。後から設定を変更しても、作成済みのコミットには反映されない。
- 上記の確認コマンドの出力や Starship のプロンプトには個人情報や作業パスが表示されることがある。ログや画面を共有する前に確認する。

### エイリアスと GitHub 認証

主なエイリアスは次のとおりだ。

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

## Podman

Podman はルートレスモードでの利用を前提とする。Docker との互換性を保つために次の設定を使う。

- `alias docker=podman`
- Podman を呼び出すラッパー `~/.local/bin/docker`
- systemd のユーザーユニット `podman.socket` と `podman.service`
- コンテナイメージの検索先は `docker.io`

systemd の `podman.socket` はユーザーごとの実行時ディレクトリで待ち受ける（`%t/podman/podman.sock`）。一方、[home.nix](./home.nix) の `shellVariables.DOCKER_HOST` は `unix:///run/user/1000/podman/podman.sock` に固定されている。

WSL の Bash で次のコマンドを実行し、表示された値が異なる場合は `DOCKER_HOST` をその値に変更する。何も表示されない場合は、先に [systemd の動作](#初回セットアップ) を確認する。

```bash
test -n "$XDG_RUNTIME_DIR" && printf 'unix://%s/podman/podman.sock\n' "${XDG_RUNTIME_DIR%/}"
```

適用後、新しい Nushell でソケットの状態と接続先を確認する。

```nu
systemctl --user is-active podman.socket
echo $env.DOCKER_HOST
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
