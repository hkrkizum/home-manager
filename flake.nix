{
  description = "Home Manager on WSL2 with git/nushell/mise/pixi/rig/podman/modern CLI";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, home-manager, ... }:
    let
      # Intel / AMD PC の一般的な WSL2
      system = "x86_64-linux";

      # ARM Windows の場合はこちら
      # system = "aarch64-linux";

      username =
        let
          user = builtins.getEnv "USER";
        in
        if user == "" then throw "USER を設定し、--impure を付けて実行してください。" else user;
      homeDirectory = "/home/${username}";

      toolBin = "${homeDirectory}/.local/bin";

      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      formatter.${system} = pkgs.nixfmt-tree;

      homeConfigurations.${username} = home-manager.lib.homeManagerConfiguration {
        inherit pkgs;

        extraSpecialArgs = {
          inherit username homeDirectory toolBin;
        };

        modules = [
          ./home.nix
        ];
      };
    };
}
