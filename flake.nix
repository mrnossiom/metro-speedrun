{
  inputs = {
    nixpkgs.url = "https://channels.nixos.org/nixos-unstable/nixexprs.tar.zst";

    rust-overlay.url = "git+https://github.com/oxalica/rust-overlay";
    rust-overlay.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs =
    {
      self,
      nixpkgs,
      rust-overlay,
    }:
    let
      inherit (nixpkgs.lib) genAttrs;

      forAllSystems = genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forAllPkgs = function: forAllSystems (system: function pkgs.${system});

      pkgs = forAllSystems (
        system:
        import nixpkgs {
          inherit system;
          overlays = [ (import rust-overlay) ];
        }
      );
    in
    {
      formatter = forAllPkgs (pkgs: pkgs.nixfmt-tree);

      packages = forAllPkgs (pkgs: rec {
        # pin packages used in workflows
        inherit (pkgs) git-pages-cli;

        default = metro-speedrun;
        metro-speedrun = pkgs.callPackage ./package.nix { };
        website = pkgs.stdenv.mkDerivation {
          name = "metro-speedrun-website";
          src = ./web;
          nativeBuildInputs = [ pkgs.typst ];
          buildPhase = "typst compile $src/main.typ --features bundle,html --format bundle $out";
        };
      });

      devShells = forAllPkgs (
        pkgs:
        let
          file-rust-toolchain = pkgs.rust-bin.fromRustupToolchainFile ./rust-toolchain.toml;
          rust-toolchain = file-rust-toolchain.override {
            extensions = [
              "rust-analyzer"
              "rust-src"
            ];
          };
        in
        {
          default = pkgs.mkShell.override { stdenv = pkgs.clangStdenv; } {
            packages = with pkgs; [
              pkg-config
              rust-toolchain
              lldb

              csvlens
              graphviz
              glpk

              clang
              scipopt-scip

              sfz
              git-pages-cli
              tinymist
              typst
            ];

            LIBCLANG_PATH = pkgs.lib.makeLibraryPath [ pkgs.libclang.lib ];
            SCIPOPTDIR = pkgs.scipopt-scip.out;
          };
        }
      );
    };
}
