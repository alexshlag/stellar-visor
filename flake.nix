# StellarVisor · the build environment and the packaged app (issue #1). Everything the engine
# links against at build time and runs against at run time, straight from nixpkgs: the webview
# (webkit2gtk crate 2.0 = webkit2gtk-4.1), the GTK stack under it, alsa (rodio's output) and dbus
# (the single-instance lock), and GStreamer, through which WebKitGTK plays sound and film.
# `nix develop` gives the build shell; `nix build` / `nix run .#default` the packaged app.
# No AppImage, no bundled older WebKit.
{
  description = "StellarVisor build environment (Tauri 2 on NixOS)";

  inputs.nixpkgs.url = "nixpkgs";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = pkgs.lib;

      # GStreamer: WebKitGTK plays sound and film through it. The packaged app is told to scan these
      # plugin directories at run time (the wrapper below); bad carries the decoders WebKit needs
      # beyond base, good and ugly. gst-libav adds the decoders for H.264/H.265.
      gstPlugins = with pkgs.gst_all_1; [
        gstreamer
        gst-plugins-base
        gst-plugins-good
        gst-plugins-ugly
        gst-plugins-bad
        gst-libav
      ];

      buildInputs = with pkgs; [
        # the webview and the GTK stack under it
        webkitgtk_4_1
        gtk3
        glib
        libsoup_3
        # alsa (rodio) and dbus (zbus, the single-instance lock)
        alsa-lib
        dbus
        # the X11 pieces x11-dl opens at run time
        libx11
        libxcursor
        libxrandr
        # fonts, and the settings GTK reads
        fontconfig
        gsettings-desktop-schemas
      ] ++ gstPlugins;

      # the .pc files and the .so files live in the store, off the default search paths
      pkgConfigInputs = buildInputs ++ lib.catAttrs "dev" buildInputs;

      # the GStreamer plugin directories, for the packaged app's wrapper
      gstPluginPaths = lib.makeSearchPath "lib/gstreamer-1.0" gstPlugins;

      # the app's own version, from the config tauri-build reads
      version = (lib.importJSON ./src-tauri/tauri.conf.json).version;

      # the packaged app (issue #1): `nix build` and `nix run .#default`. The Rust manifest lives
      # under src-tauri, so the build starts there; the frontend directory the config points at
      # travels with the whole repo.
      package = pkgs.rustPlatform.buildRustPackage rec {
        pname = "stellarvisor";
        inherit version;

        src = lib.cleanSourceWith {
          src = ./.;
          # build artifacts of earlier runs, not part of the source
          filter = path: type:
            let base = baseNameOf path;
            in base != "target" && base != "node_modules" && base != "dist";
        };
        # flake sources unpack into a directory named "source"; cargo runs from there into src-tauri
        sourceRoot = "source/src-tauri";
        cargoLock.lockFile = ./src-tauri/Cargo.lock;

        nativeBuildInputs = with pkgs; [
          pkg-config
          clang           # the linker rustc drives
          wrapGAppsHook3  # wraps the binary; see the note below
        ];
        inherit buildInputs;

        # the crate tests compile the whole app a second time; they run in the dev shell and CI
        doCheck = false;

        # The gapps hook is what makes the packaged binary usable from a terminal. It prefixes
        # XDG_DATA_DIRS with the GSettings schema dirs of the build inputs (gsettings-desktop-schemas,
        # gtk3, pipewire), adds the dconf GIO module and the gdk-pixbuf loader path, and picks up
        # GST_PLUGIN_SYSTEM_PATH_1_0 on its own - so no manual wrapProgram is needed here. GLib looks
        # for glib-2.0/schemas/gschemas.compiled inside XDG_DATA_DIRS; without the hook the binary
        # finds no schema at all on a system that has no global schema dir, and WebKitGTK then
        # reports a garbage viewport, rendering the UI as bare HTML.
        GST_PLUGIN_SYSTEM_PATH_1_0 = gstPluginPaths;

        # The desktop entry and the icons, so a launcher finds the app and the window manager groups
        # its window with the entry. share/applications reaches the launcher through XDG_DATA_DIRS (the
        # user profile's share dir), and the hicolor icons are what Icon=stellarvisor resolves to.
        # StartupWMClass is the App ID the window really carries, so niri pairs window and entry.
        postInstall = ''
          install -Dm644 ../packaging/stellarvisor.desktop "$out/share/applications/stellarvisor.desktop"
          install -Dm644 icons/32x32.png "$out/share/icons/hicolor/32x32/apps/stellarvisor.png"
          install -Dm644 icons/64x64.png "$out/share/icons/hicolor/64x64/apps/stellarvisor.png"
          install -Dm644 icons/128x128.png "$out/share/icons/hicolor/128x128/apps/stellarvisor.png"
          install -Dm644 app-icon.png "$out/share/icons/hicolor/1024x1024/apps/stellarvisor.png"
        '';

        meta = with pkgs.lib; {
          description = "A very light reader and editor for your files";
          license = licenses.gpl3Plus;
          mainProgram = "stellarvisor";
        };
      };
    in {
      devShells.${system}.default = pkgs.mkShell {
        packages = with pkgs; [
          rustc
          cargo
          clippy
          rustfmt
          nodejs        # tools/check.mjs, the interface checks CI runs
          pkg-config
          clang         # the linker rustc drives
        ];
        inherit buildInputs;

        PKG_CONFIG_PATH = lib.makeSearchPath "lib/pkgconfig" pkgConfigInputs;
        LD_LIBRARY_PATH = lib.makeLibraryPath buildInputs;

        shellHook = ''
          # rustup's shim must not steal the toolchain from this shell
          unset RUSTUP_TOOLCHAIN RUSTUP_HOME 2>/dev/null || true
          echo "StellarVisor build shell"
          echo "  rustc:    $(rustc --version)"
          echo "  webkit:   $(pkg-config --modversion webkit2gtk-4.1 2>/dev/null || echo MISSING)"
          echo "  build:    cd src-tauri && cargo build --release, then run target/release/stellarvisor"
        '';
      };

      packages.${system}.default = package;

      # `nix run .#default` / `nix run github:alexshlag/stellar-visor` launches the packaged app
      apps.${system}.default = {
        type = "app";
        program = "${package}/bin/stellarvisor";
      };
    };
}