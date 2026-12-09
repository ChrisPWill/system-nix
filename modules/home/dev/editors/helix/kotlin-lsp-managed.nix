# Helix cannot compute per-workspace state, so this wrapper does what the
# Neovim `kotlin_lsp` config does in Lua (modules/home/dev/editors/neovim/
# config/lua/plugins/lsp/servers.lua): see "Kotlin" in neovim/docs/kotlin.md
# for why each setting exists.
{
  writeShellApplication,
  coreutils,
  kotlin-lsp,
}:
writeShellApplication {
  name = "kotlin-lsp-managed";
  runtimeInputs = [coreutils kotlin-lsp];
  text = ''
    # Nearest Gradle/Maven build file, like Neovim's root_markers: rooting at
    # the VCS root would import a whole monorepo as one Kotlin workspace.
    root=$PWD
    dir=$PWD
    while [ "$dir" != "/" ]; do
      for marker in settings.gradle settings.gradle.kts build.gradle build.gradle.kts pom.xml; do
        if [ -e "$dir/$marker" ]; then
          root=$dir
          break 2
        fi
      done
      dir=$(dirname "$dir")
    done

    # The server holds an exclusive lock on its system path and exits if
    # another process has it, so each workspace gets its own, and Helix's is
    # separate from Neovim's (.../nvim/kotlin-lsp/<binary>/<key>).
    key=$(printf '%s' "$root" | sha256sum | cut -c1-12)
    base="''${XDG_CACHE_HOME:-$HOME/.cache}/kotlin-lsp/helix/$key"
    mkdir -p "$base"

    # The bundled intellij-server.vmoptions caps the heap at 2g; later flags
    # win. A private user.home avoids JetBrains' global cache lock, which
    # would otherwise hide ~/.gradle, so Gradle's home is pinned back.
    export IJ_JAVA_OPTIONS="-Duser.home=$base/home -Xmx6g"
    export GRADLE_USER_HOME="''${GRADLE_USER_HOME:-$HOME/.gradle}"

    exec kotlin-lsp --system-path "$base/system" "$@"
  '';
}
