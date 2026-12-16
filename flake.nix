# Nix Packages https://search.nixos.org/packages
# Home Manager https://home-manager-options.extranix.com
{
  description = "Example nix-darwin system flake";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:LnL7/nix-darwin";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";

    # master tracks nixpkgs-unstable; a release branch breaks when unstable drops old lib aliases
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";

    # https://herdr.dev — terminal workspace manager for AI coding agents
    herdr.url = "github:herdrdev/herdr";

    # Builds Python packages that nixpkgs lacks straight from a uv.lock;
    # used for headroom.ai in ./pkgs/headroom.
    pyproject-nix.url = "github:pyproject-nix/pyproject.nix";
    pyproject-nix.inputs.nixpkgs.follows = "nixpkgs";

    uv2nix.url = "github:pyproject-nix/uv2nix";
    uv2nix.inputs.pyproject-nix.follows = "pyproject-nix";
    uv2nix.inputs.nixpkgs.follows = "nixpkgs";

    pyproject-build-systems.url = "github:pyproject-nix/build-system-pkgs";
    pyproject-build-systems.inputs.pyproject-nix.follows = "pyproject-nix";
    pyproject-build-systems.inputs.uv2nix.follows = "uv2nix";
    pyproject-build-systems.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs@{ self, nix-darwin, nixpkgs, home-manager, herdr
                   , pyproject-nix, uv2nix, pyproject-build-systems }:
  let
    configuration = { pkgs, lib, ... }: let
      headroom = pkgs.callPackage ./pkgs/headroom {
        inherit pyproject-nix uv2nix pyproject-build-systems;
      };
    in {
      # List packages installed in system profile. To search by name, run:
      # $ nix-env -qaP | grep wget

      environment = {
        systemPackages = [ 
          pkgs.home-manager
          pkgs.awscli2
          # git over AWS credentials instead of an SSH key: codecommit::eu-central-1://ib-prod@<repo>
          pkgs.git-remote-codecommit
          # AWS access keys in the macOS Keychain instead of ~/.aws/credentials
          pkgs.aws-vault
          pkgs.nodejs_24
          pkgs.pnpm
          pkgs.gh
          # Pin Anthropic's release while nixpkgs trails behind it.
          (pkgs.claude-code.override {
            manifest = {
              version = "2.1.346";
              platforms.darwin-arm64 = {
                binary = "claude.zst";
                checksum = "c9458c623c8ed12e01f97fd75e7bacb5e401a624b7da2ede0c346e44d30541a3";
              };
            };
          })
          pkgs.exiftool
          pkgs.ffmpeg
          herdr.packages.${pkgs.system}.default
          headroom
        ];
        shells = [
          pkgs.bashInteractive
          pkgs.zsh
          pkgs.fish
        ];
      };

      fonts.packages =[
        pkgs.nerd-fonts.monaspace
      ];

      # Necessary for using flakes on this system.
      nix.settings.experimental-features = "nix-command flakes";

      # Used for backwards compatibility, please read the changelog before changing.
      # $ darwin-rebuild changelog
      system = {
        primaryUser = "Mo";
        stateVersion = 5;
        configurationRevision = self.rev or self.dirtyRev or null;

        # can be found by running: `defaults find ${word}`
        defaults.CustomUserPreferences = {
          "com.apple.WindowManager" = {
            EnableTiledWindowMargins = 0;
          };
          # "Apple Global Domain" = {
          #  "com.apple.trackpad.scaling" = 5;
          #};
        };

      };
      # Add ability to used TouchID for sudo authentication
      security.pam.services.sudo_local.touchIdAuth = true;

      users.users.mo = {
        name = "Mo";
        home = "/Users/Mo";
      };

      homebrew = {
        enable = true;
        # updates homebrew packages on activation,
        # can make darwin-rebuild much slower (otherwise i'd forget to do it ever though)
        onActivation.autoUpdate = true;
        onActivation.upgrade = true;
        # Anything not listed below gets uninstalled on activation, so these
        # lists are the full picture of what Homebrew manages.
        onActivation.cleanup = "uninstall";
        casks = [
          "signal"
          "phpstorm"
          "visual-studio-code"
          "docker-desktop"
          "spotify"
          "codex"
          "steam"
          "brave-browser"
          "sublime-text"
          "tripmode"
          "secretive"
        ];
        brews = [
          "autojump"
          "cocoapods"
          "beads"
          "aws-sam-cli"
          # The docker CLI; docker-desktop above is just the app.
          "docker"
          "exiftool"
        ];
#        masApps = {
#          "Bitwarden" = 1352778147;
#        };
      };

      programs = {
        # Create /etc/zshrc that loads the nix-darwin environment.
        zsh.enable = true;
        fish.enable = true;

      };

      # The platform the configuration will be used on.
      nixpkgs.hostPlatform = "aarch64-darwin";

      # claude-code has an unfree licence; allow just that one rather than
      # opening the door to every unfree package.
      nixpkgs.config.allowUnfreePredicate = pkg:
        builtins.elem (lib.getName pkg) [ "claude-code" ];
    };
  in
  {
    # Build darwin flake using:
    # $ darwin-rebuild build --flake .#MacBook
    darwinConfigurations."MacBook" = nix-darwin.lib.darwinSystem {
      modules = [ configuration ];
    };

    # Standalone home-manager configuration entrypoint
    # Available through 'home-manager switch --flake .#Mo -b backup'
    homeConfigurations = {
        "Mo" = home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.aarch64-darwin;
          extraSpecialArgs = {
            inherit self inputs;
          };
          modules = [ ./home-manager/home.nix ];
        };
      };
  };
}
