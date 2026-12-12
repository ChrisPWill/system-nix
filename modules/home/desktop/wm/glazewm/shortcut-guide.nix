{
  lib,
  bindings,
  gamingMode,
}: let
  actionLabels = {
    "cmd+alt+shift-slash" = "Show this shortcut guide";
    "cmd+alt-space" = "Change tiling split direction";
    "cmd+alt-f" = "Toggle maximized";
    "cmd+alt+shift-f" = "Toggle borderless fullscreen";
    "cmd+alt+shift-t" = "Toggle floating";
    "cmd+alt+shift-v" = "Cycle focus between tiled, floating and fullscreen windows";
  };
  keyLabels = {
    slash = "/";
    minus = "−";
    equal = "=";
    comma = ",";
    period = ".";
    pagedown = "Page Down";
    pageup = "Page Up";
  };
  capitalize = value: lib.toUpper (builtins.substring 0 1 value) + builtins.substring 1 (-1) value;
  formatBinding = bind: let
    parts = lib.splitString "-" bind.key;
    modifiers = lib.splitString "+" (builtins.head parts);
    leader =
      if lib.elem "shift" modifiers
      then "Shifted Leader"
      else "Leader";
    key = lib.last parts;
    chord = lib.concatStringsSep " + " ([leader] ++ lib.optional (lib.elem "ctrl" modifiers) "Ctrl" ++ [(keyLabels.${key} or (capitalize key))]);
    command = lib.replaceStrings [" --direction " " --" "-"] [" " " " " "] bind.glazewm;
    action =
      actionLabels.${
        bind.key
      } or (
        if bind.description == null
        then capitalize command
        else bind.description
      );
  in "${chord} — ${action}";
in ''
  Windows desktop shortcuts

  Leader: hold Caps Lock, or hold Left Win + Left Alt.
  Shifted Leader: double-tap Caps Lock and hold the second tap, or add Shift
  to Left Win + Left Alt. To open this guide, use Shifted Leader + /.
  Tap Caps Lock three times quickly to toggle Caps Lock.

  Win + V             Windows Clipboard History
  Win + L             Lock Windows
  ${lib.optionalString gamingMode ''
    Ctrl + Alt + Shift + G — Toggle Gaming Mode
    You can also search Start for Toggle Gaming Mode.
  ''}
  All shared GlazeWM bindings

  ${lib.concatMapStringsSep "\n" formatBinding bindings}
''
