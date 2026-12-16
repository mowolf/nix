{ pkgs, inputs, ... }:
{
  imports = [ ./aws-vault.nix ];

  home = {
    username = "Mo";
    homeDirectory = "/Users/Mo";
    stateVersion = "25.05";
    packages = [
      pkgs.nix-your-shell
    ];
  };

  programs.home-manager.enable = true;
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  programs.fish = {
    enable = true;
    interactiveShellInit = ''
      nix-your-shell fish | source
    '';
    plugins = [
      {
        name = "fish-completion-sync";
        src = pkgs.fetchFromGitHub {
          owner = "pfgray";
          repo = "fish-completion-sync";
          rev = "f75ed04e98b3b39af1d3ce6256ca5232305565d8";
          sha256 = "0q3i0vgrfqzbihmnxghbfa11f3449zj6rkys4vpncdmzb18lqsy2";
        };
      }
    ];
  };
  programs.starship = {
    enable = true;
    settings = {
      git_commit.only_detached = false;
      time.disabled = false;
      direnv.disabled = false;
      status.disabled = false;
      sudo.disabled = false;
    };
  };

    programs.git = {
      enable = true;
      settings.alias = {
        s = "status -s";
      };
    };

    programs.delta = {
      enable = true;
      enableGitIntegration = true;
    };

    programs.eza = {
      enable = true;
      icons = "auto";
    };

    programs.bat = {
      enable = true;
      config = {
        theme = "gruvbox-dark";
      };
    };

    programs.fzf.enable = true;
    programs.jq.enable = true;

  # add my custom stuff to fish config
  xdg.configFile.fish-integration = {
    source = ./config.cloud.fish;
    target = "fish/conf.d/config.fish";
  };

  # programs to run on startup
/*  launchd.agents = {
    iterm2 = {
      enable = true;
      config = {
        Program = "/run/current-system/sw/bin/iterm2";
        RunAtLoad = true;
      };
    };
    };*/
}
