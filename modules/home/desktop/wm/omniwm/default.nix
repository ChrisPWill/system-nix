{
  config,
  lib,
  pkgs,
  ...
}: let
  settingsFormat = pkgs.formats.json {};

  omniwmLib = import ./lib.nix {inherit lib;};

  stylixColor = name: omniwmLib.colorFromHex "#${config.lib.stylix.colors.${name}}";
  appRules = import ./app-rules.nix {inherit omniwmLib;};
  workspaces = import ./workspaces.nix {inherit omniwmLib;};

  settings = {
    monitorBarOverrides = [];
    monitorDwindleOverrides = [];
    monitorGapOverrides = [];
    monitorNiriOverrides = [];
    monitorOrientationOverrides = [];
    monitorRoutingOverrides = [];

    appearance = {
      tabRailAppIcons = false;
    };

    borders = {
      enabled = false;
      width = 2.0;
      color = stylixColor "base0D";
    };

    dwindle = {
      defaultSplitRatio = 1.0;
      moveToRootStable = true;
      singleWindowFit = "1920x1440";
      smartSplit = false;
      splitWidthMultiplier = 1.0;
      useGlobalGaps = true;
    };

    clipboard = {
      historyEnabled = false;
      ignoredTypes = [];
      maxItemBytes = 8388608;
      maxItems = 200;
      maxTotalBytes = 67108864;
    };

    focus = {
      crossesMonitorAtEdge = false;
      followsMouse = false;
      followsWindowToMonitor = true;
      lockModifier = "off";
      moveCrossesMonitorAtEdge = false;
      moveMouseToFocusedWindow = false;
    };

    gaps = {
      size = 4.0;
      outer = {
        bottom = 0.0;
        left = 0.0;
        right = 0.0;
        top = 0.0;
      };
    };

    general = {
      animationSpeed = 1.0;
      animationsEnabled = true;
      defaultLayoutType = "niri";
      hotkeysEnabled = false;
      ipcEnabled = true;
      preventSleepEnabled = false;
      systemHyperTrigger = "None";
      updateChecksEnabled = true;
    };

    gestures = {
      fingerCount = 3;
      invertDirection = true;
      mouseResizeModifier = "option";
      overviewGestureEnabled = false;
      overviewGestureFingerCount = 4;
      scrollEnabled = true;
      scrollModifierKey = "optionShift";
      scrollSensitivity = 5.0;
      trackpadScrollStyle = "snap";
      # Vertical 3-finger swipe switches workspaces. Requires macOS's Mission
      # Control 3/4-finger vertical swipe gesture to be disabled (System
      # Settings > Trackpad > More Gestures), otherwise it intercepts the swipe.
      workspaceSwipeEnabled = true;
      workspaceSwipeFingerCount = 3;
      workspaceSwipeAxis = "vertical";
      # Since the Luau migration this controls window resize speed only.
      windowGestureSensitivity = 1.0;
      windowMoveEnabled = false;
      windowMoveFingerCount = 4;
      windowResizeEnabled = false;
      windowResizeFingerCount = 3;
    };

    mouseWarp = {
      constrainToArrangement = false;
      enabled = true;
      margin = 1;
    };

    niri = {
      alwaysCenterSingleColumn = false;
      centerFocusedColumn = "never";
      containerPrimarySpanPresets = [
        0.3333333333333333
        0.5
        0.6666666666666666
      ];
      defaultContainerPrimarySpan = 0.5;
      edgeGaps = true;
      infiniteLoop = false;
      singleWindowFit = "fill";
      visibleContainerCount = 2;
    };

    overview = {
      enabled = true;
      invertScrollDirection = false;
      matchFocusBorder = true;
      mouseScrollSpeed = 1.0;
      zoom = 1.0;
      backdrop = {
        red = 0.05;
        green = 0.05;
        blue = 0.08;
        alpha = 1.0;
      };
      windowBorders = {
        normal = {
          red = 0.3;
          green = 0.3;
          blue = 0.35;
          alpha = 0.5;
        };
        hovered = {
          red = 0.4;
          green = 0.6;
          blue = 1.0;
          alpha = 1.0;
        };
        selected = {
          red = 0.3;
          green = 0.8;
          blue = 0.4;
          alpha = 1.0;
        };
      };
    };

    hiddenBar = {
      enabled = true;
      hiddenBundleIDs = [];
      rehideIntervalSeconds = 5.0;
    };

    quakeTerminal = {
      animationDuration = 0.2;
      autoHide = false;
      enabled = true;
      heightPercent = 50.0;
      # backgroundEffect = "standardBlur";
      # backgroundBlurRadius = 0;
      monitorMode = "focusedWindow";
      opacity = 1.0;
      position = "center";
      widthPercent = 50.0;
    };

    statusBar = {
      showAppNames = false;
      showWorkspaceName = false;
      useWorkspaceId = false;
    };

    workspaceBar = {
      backgroundOpacity = 0.1;
      deduplicateAppIcons = false;
      enabled = true;
      excludedBundleIDs = [];
      height = 24.0;
      hideEmptyWorkspaces = false;
      hoverPreviewsEnabled = true;
      iconOverrides = {};
      notchActiveZoneWidth = 180.0;
      notchMode = "moveBelowMenuBar";
      notificationBadgeRefreshIntervalSeconds = 5.0;
      notificationBadges = "off";
      position = "overlappingMenuBar";
      reserveLayoutSpace = true;
      revealModifier = "off";
      revealHoldMilliseconds = 200.0;
      showAccentHighlights = true;
      showFloatingWindows = false;
      showItemBackgrounds = true;
      showLabels = true;
      solidBlackBackground = false;
      systemStatsButton = false;
      transparentBackground = false;
      windowLevel = "popup";
      xOffset = 0.0;
      yOffset = 0.0;
      accentColor = stylixColor "base0D";
      textColor = stylixColor "base05";
    };

    hotkeys = [
      # Bound via skhd (cmd+alt+shift-slash -> omniwmctl command open-command-palette, see
      # shared-keybinds.nix) instead, since the built-in binding clashes with macOS's
      # "select previous input source" shortcut.
      {
        id = "openCommandPalette";
        binding = "Unassigned";
      }
      {
        id = "setWindowMark";
        binding = "Unassigned";
      }
      {
        id = "removeWindowMark";
        binding = "Unassigned";
      }
    ];

    inherit appRules;
    inherit workspaces;
  };

  # OmniWM owns the monitor topology and GUI-maintained collections. Everything
  # else remains policy managed while unknown keys are preserved by the merge.
  policySettings =
    (builtins.removeAttrs settings [
      "monitorBarOverrides"
      "monitorDwindleOverrides"
      "monitorGapOverrides"
      "monitorNiriOverrides"
      "monitorOrientationOverrides"
      "monitorRoutingOverrides"
    ])
    // {
      hiddenBar = builtins.removeAttrs settings.hiddenBar ["hiddenBundleIDs"];
      workspaceBar = builtins.removeAttrs settings.workspaceBar [
        "excludedBundleIDs"
        "iconOverrides"
      ];
    };

  seedFile = settingsFormat.generate "omniwm-settings-seed.json" settings;
  policyFile = settingsFormat.generate "omniwm-settings-policy.json" policySettings;
  # OmniWM stopped reading settings.toml when it moved to Luau settings.
  configPath = "${config.xdg.configHome}/omniwm/settings.luau";
  stateDir = "${config.xdg.stateHome}/system-nix/omniwm";

  mergeSettings = pkgs.writeShellApplication {
    name = "omniwm-config-merge";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.diffutils
      pkgs.jq
      pkgs.luau
    ];
    text = ''
      export OMNIWM_CONFIG_PATH=${lib.escapeShellArg configPath}
      export OMNIWM_STATE_DIR=${lib.escapeShellArg stateDir}
      export OMNIWM_SEED_PATH=${lib.escapeShellArg seedFile}
      export OMNIWM_POLICY_PATH=${lib.escapeShellArg policyFile}
      export OMNIWM_MERGE_FILTER=${./merge-settings.jq}
      export OMNIWM_RENDER_FILTER=${./json-to-luau.jq}
      export OMNIWM_LUAU_DUMPER=${./luau-to-json.luau}

      ${builtins.readFile ./merge-settings.sh}
    '';
  };

  active = pkgs.stdenv.hostPlatform.isDarwin && config.appApproved.omniwm;
in {
  home.packages = lib.optionals active [mergeSettings];

  home.activation.mergeOmniwmSettings = lib.mkIf active (lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${lib.getExe mergeSettings}
  '');
}
