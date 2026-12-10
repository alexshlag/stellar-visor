# StellarVisor · the build environment. Everything the engine links against at
# build time and runs against at run time, straight from nixpkgs: the webview
# (webkit2gtk crate 2.0 = webkit2gtk-4.1), the GTK stack under it, alsa (rodio's
# output) and dbus (the single-instance lock), and GStreamer, through which
# WebKitGTK plays sound and film. No AppImage, no bundled older WebKit.
{
  description = "StellarVisor build environment (Tauri 2 on NixOS)";

  inputs.nixpkgs.url = "nixpkgs";

  outputs = { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      lib = pkgs.lib;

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
        xorg.libX11
        xorg.libXcursor
        xorg.libXrandr
        # fonts, and the settings GTK reads
        fontconfig
        gsettings-desktop-schemas
        # GStreamer: WebKitGTK plays sound and film through it
        gst_all_1.gstreamer
        gst_all_1.gst-plugins-base
        gst_all_1.gst-plugins-good
        gst_all_1.gst-plugins-ugly
      ];

      # the .pc files and the .so files live in the store, off the default search paths
      pkgConfigInputs = buildInputs ++ lib.catAttrs "dev" buildInputs;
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
    };
}