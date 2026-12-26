{
  flake.modules.homeManager.apps-minimal = { pkgs, lib, config, inputs, ... }: let
    catCatch = pkgs.stdenvNoCC.mkDerivation rec {
      pname = "cat-catch";
      version = "2.7.4";
      src = pkgs.fetchurl {
        url = "https://addons.mozilla.org/firefox/downloads/file/5170950/cat_catch-${version}.xpi";
        hash = "sha256-9O25pUbtAQCQOghX1gHIPDqCZjDBP29/6BWSmRkGcfw=";
      };
      dontUnpack = true;
      installPhase = ''
        runHook preInstall
        mkdir -p "$out/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}"
        cp "$src" "$out/share/mozilla/extensions/{ec8030f7-c20a-464f-9b0e-13a3a9e97384}/xifangczy@gmail.com.xpi"
        runHook postInstall
      '';
      passthru.addonId = "xifangczy@gmail.com";
      meta = {
        description = "Cat Catch (猫抓) media sniffer/downloader extension";
        homepage = "https://github.com/xifangczy/cat-catch";
        platforms = lib.platforms.all;
      };
    };

  in {
    programs.firefox = {
      enable = true;

      languagePacks = [ "en-US" ];

      policies = {
        # Updates & Background Services
        AppAutoUpdate                 = false;
        BackgroundAppUpdate           = false;

        # Feature Disabling
        DisableBuiltinPDFViewer       = true;
        DisableFirefoxStudies         = true;
        DisableFirefoxAccounts        = false;
        DisableFirefoxScreenshots     = true;
        DisableForgetButton           = true;
        DisableMasterPasswordCreation = true;
        DisableProfileImport          = true;
        DisableProfileRefresh         = true;
        DisableSetDesktopBackground   = true;
        DisablePocket                 = true;
        DisableTelemetry              = true;
        DisableFormHistory            = false;
        DisablePasswordReveal         = true;

        # Access Restrictions
        BlockAboutConfig              = true;
        BlockAboutProfiles            = true;
        BlockAboutSupport             = true;

        # UI and Behavior
        DontCheckDefaultBrowser       = true;
        HardwareAcceleration          = false;
        OfferToSaveLogins             = false;
        DefaultDownloadDirectory      = "${config.my.home}/Downloads";
      };

      profiles.default = {
        isDefault = true;
        extensions.packages = [ config.programs.spectra.vault.browser.extension catCatch ];
      };
    };
  };
}
