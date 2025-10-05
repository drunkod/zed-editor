{
  description = "Zed Editor wrapped for non-root environments with GPU support";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };

        # Create a wrapper script for Zed with Vulkan support
        zed-wrapped = pkgs.writeShellScriptBin "zed" ''
          export BROWSER="${pkgs.chromium}/bin/chromium"
          export DEFAULT_BROWSER="${pkgs.chromium}/bin/chromium"
          export CHROME_EXECUTABLE="${pkgs.chromium}/bin/chromium"

          # Override xdg-open to use chromium for http/https
          export PATH="${pkgs.lib.makeBinPath [ pkgs.chromium pkgs.xdg-utils ]}:$PATH"

          # Create temporary xdg config to override browser
          export XDG_CONFIG_HOME="''${XDG_CONFIG_HOME:-$HOME/.config}"
          mkdir -p "$XDG_CONFIG_HOME/zed"

          # Vulkan/GPU support
          export VK_LAYER_PATH="${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d"
          export VK_ICD_FILENAMES="${pkgs.mesa.drivers}/share/vulkan/icd.d/intel_icd.x86_64.json:${pkgs.mesa.drivers}/share/vulkan/icd.d/radeon_icd.x86_64.json"

          # Wrapper for xdg-open that forces chromium
          export PATH="$(mktemp -d):$PATH"
          cat > "$(dirname $(which xdg-open 2>/dev/null || echo /tmp))/xdg-open" << 'XDGEOF'
          #!/bin/sh
          # Intercept xdg-open calls and redirect http/https to chromium
          URL="$1"
          case "$URL" in
            http://*|https://*)
              exec "${pkgs.chromium}/bin/chromium" "$URL"
              ;;
            *)
              exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
              ;;
          esac
          XDGEOF
          chmod +x "$(dirname $(which chromium))/xdg-open"

          # Run zeditor
          exec ${pkgs.zed-editor}/bin/zeditor "$@"
        '';

        # Simpler approach - just override xdg-open
        zed-wrapped-simple = pkgs.writeShellScriptBin "zed" ''
          export BROWSER="${pkgs.chromium}/bin/chromium"
          export DEFAULT_BROWSER="${pkgs.chromium}/bin/chromium"

          # Vulkan/GPU support
          export VK_LAYER_PATH="${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d"
          export VK_ICD_FILENAMES="${pkgs.mesa.drivers}/share/vulkan/icd.d/intel_icd.x86_64.json:${pkgs.mesa.drivers}/share/vulkan/icd.d/radeon_icd.x86_64.json"

          # Create a wrapper for xdg-open in a temp directory
          WRAP_DIR=$(mktemp -d)
          cat > "$WRAP_DIR/xdg-open" << 'XDGEOF'
          #!/bin/sh
          URL="$1"
          case "$URL" in
            http://*|https://*|www.*)
              exec "${pkgs.chromium}/bin/chromium" "$URL" &
              ;;
            *)
              exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
              ;;
          esac
          XDGEOF
          chmod +x "$WRAP_DIR/xdg-open"

          # Put our wrapper first in PATH
          export PATH="$WRAP_DIR:${pkgs.lib.makeBinPath [ pkgs.chromium pkgs.xdg-utils ]}:$PATH"

          # Run zeditor
          exec ${pkgs.zed-editor}/bin/zeditor "$@"
        '';

        # Debug wrapper
        zed-wrapped-debug = pkgs.writeShellScriptBin "zed" ''
          export BROWSER="${pkgs.chromium}/bin/chromium"
          export DEFAULT_BROWSER="${pkgs.chromium}/bin/chromium"

          # Vulkan/GPU support
          export VK_LAYER_PATH="${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d"
          export VK_ICD_FILENAMES="${pkgs.mesa.drivers}/share/vulkan/icd.d/intel_icd.x86_64.json:${pkgs.mesa.drivers}/share/vulkan/icd.d/radeon_icd.x86_64.json"

          # Create a wrapper for xdg-open with debug output
          WRAP_DIR=$(mktemp -d)
          cat > "$WRAP_DIR/xdg-open" << 'XDGEOF'
          #!/bin/sh
          echo "[xdg-open wrapper] Called with: $@" >&2
          URL="$1"
          case "$URL" in
            http://*|https://*|www.*)
              echo "[xdg-open wrapper] Opening URL in Chromium: $URL" >&2
              exec "${pkgs.chromium}/bin/chromium" "$URL" &
              ;;
            *)
              echo "[xdg-open wrapper] Passing to real xdg-open: $@" >&2
              exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
              ;;
          esac
          XDGEOF
          chmod +x "$WRAP_DIR/xdg-open"

          export PATH="$WRAP_DIR:${pkgs.lib.makeBinPath [ pkgs.chromium pkgs.xdg-utils ]}:$PATH"

          export RUST_LOG=debug
          export RUST_BACKTRACE=1

          echo "=== Zed Debug Diagnostics ==="
          echo "Binary: ${pkgs.zed-editor}/bin/zeditor"
          echo "Browser: $BROWSER"
          echo "Display: $DISPLAY"
          echo "xdg-open wrapper: $WRAP_DIR/xdg-open"
          echo ""
          echo "Testing xdg-open wrapper:"
          which xdg-open
          echo ""
          echo "GPU/Vulkan info:"
          echo "VK_ICD_FILENAMES: $VK_ICD_FILENAMES"
          echo ""
          echo "Running zeditor in foreground with full logging..."
          echo "Click a link in Zed and watch for xdg-open wrapper messages"
          echo "=============================="
          echo ""

          ${pkgs.zed-editor}/bin/zeditor --foreground "$@" 2>&1

          EXIT_CODE=$?
          echo ""
          echo "=============================="
          echo "Zed exited with code: $EXIT_CODE"
          rm -rf "$WRAP_DIR"
          exit $EXIT_CODE
        '';

        # Verbose wrapper
        zed-wrapped-verbose = pkgs.writeShellScriptBin "zed" ''
          export BROWSER="${pkgs.chromium}/bin/chromium"
          export DEFAULT_BROWSER="${pkgs.chromium}/bin/chromium"

          # Vulkan/GPU support
          export VK_LAYER_PATH="${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d"
          export VK_ICD_FILENAMES="${pkgs.mesa.drivers}/share/vulkan/icd.d/intel_icd.x86_64.json:${pkgs.mesa.drivers}/share/vulkan/icd.d/radeon_icd.x86_64.json"

          # Create xdg-open wrapper
          WRAP_DIR=$(mktemp -d)
          cat > "$WRAP_DIR/xdg-open" << 'XDGEOF'
          #!/bin/sh
          URL="$1"
          case "$URL" in
            http://*|https://*|www.*)
              exec "${pkgs.chromium}/bin/chromium" "$URL" &
              ;;
            *)
              exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
              ;;
          esac
          XDGEOF
          chmod +x "$WRAP_DIR/xdg-open"

          export PATH="$WRAP_DIR:${pkgs.lib.makeBinPath [ pkgs.chromium pkgs.xdg-utils ]}:$PATH"
          export RUST_LOG=debug
          export ZED_LOG=debug

          exec ${pkgs.zed-editor}/bin/zeditor --foreground "$@"
        '';

      in
      {
        packages = {
          default = zed-wrapped-simple;
          verbose = zed-wrapped-verbose;
          debug = zed-wrapped-debug;
        };

        apps = {
          default = {
            type = "app";
            program = "${zed-wrapped-simple}/bin/zed";
          };
          verbose = {
            type = "app";
            program = "${zed-wrapped-verbose}/bin/zed";
          };
          debug = {
            type = "app";
            program = "${zed-wrapped-debug}/bin/zed";
          };
        };

        devShells = {
          # Default shell
          default = pkgs.mkShell {
            buildInputs = with pkgs; [
              zed-editor
              chromium
              xdg-utils
              vulkan-loader
              vulkan-validation-layers
              mesa
              libGL
            ];

            shellHook = ''
              export BROWSER="${pkgs.chromium}/bin/chromium"
              export DEFAULT_BROWSER="${pkgs.chromium}/bin/chromium"
              export VK_LAYER_PATH="${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d"
              export VK_ICD_FILENAMES="${pkgs.mesa.drivers}/share/vulkan/icd.d/intel_icd.x86_64.json:${pkgs.mesa.drivers}/share/vulkan/icd.d/radeon_icd.x86_64.json"

              # Create xdg-open wrapper
              WRAP_DIR=$(mktemp -d)
              cat > "$WRAP_DIR/xdg-open" << 'XDGEOF'
              #!/bin/sh
              URL="$1"
              case "$URL" in
                http://*|https://*|www.*)
                  exec "${pkgs.chromium}/bin/chromium" "$URL" &
                  ;;
                *)
                  exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
                  ;;
              esac
              XDGEOF
              chmod +x "$WRAP_DIR/xdg-open"
              export PATH="$WRAP_DIR:$PATH"

              alias zed="${pkgs.zed-editor}/bin/zeditor"
              alias test-browser='chromium https://google.com &'

              echo "Zed Editor development environment ready"
              echo "GPU/Vulkan support enabled"
              echo "Browser: Chromium (xdg-open wrapper active)"
              echo ""
              echo "Test browser: test-browser"
              echo "Run Zed: zed [path]"

              # Cleanup on exit
              trap "rm -rf $WRAP_DIR" EXIT
            '';
          };

          # Debug shell
          debug = pkgs.mkShell {
            buildInputs = with pkgs; [
              zed-editor
              chromium
              xdg-utils
              vulkan-loader
              vulkan-validation-layers
              vulkan-tools
              mesa
              libGL
              glxinfo
              strace
            ];

            shellHook = ''
              export BROWSER="${pkgs.chromium}/bin/chromium"
              export DEFAULT_BROWSER="${pkgs.chromium}/bin/chromium"
              export VK_LAYER_PATH="${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d"
              export VK_ICD_FILENAMES="${pkgs.mesa.drivers}/share/vulkan/icd.d/intel_icd.x86_64.json:${pkgs.mesa.drivers}/share/vulkan/icd.d/radeon_icd.x86_64.json"
              export RUST_LOG=debug
              export RUST_BACKTRACE=1

              # Create xdg-open wrapper with debug
              WRAP_DIR=$(mktemp -d)
              cat > "$WRAP_DIR/xdg-open" << 'XDGEOF'
              #!/bin/sh
              echo "[xdg-open wrapper] Called with: $@" >&2
              URL="$1"
              case "$URL" in
                http://*|https://*|www.*)
                  echo "[xdg-open wrapper] Opening in Chromium: $URL" >&2
                  exec "${pkgs.chromium}/bin/chromium" "$URL" &
                  ;;
                *)
                  echo "[xdg-open wrapper] Using real xdg-open: $@" >&2
                  exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
                  ;;
              esac
              XDGEOF
              chmod +x "$WRAP_DIR/xdg-open"
              export PATH="$WRAP_DIR:$PATH"

              alias zed="${pkgs.zed-editor}/bin/zeditor --foreground"
              alias test-xdg='xdg-open https://google.com'

              echo "========================================="
              echo "Zed DEBUG Environment with GPU support"
              echo "========================================="
              echo ""
              echo "xdg-open wrapper active at: $WRAP_DIR/xdg-open"
              echo "Test: test-xdg (should open Chromium)"
              echo ""
              echo "Run: zed [path]"
              echo "Click links and watch for wrapper messages"

              trap "rm -rf $WRAP_DIR" EXIT
            '';
          };

          # Verbose shell
          verbose = pkgs.mkShell {
            buildInputs = with pkgs; [
              zed-editor
              chromium
              xdg-utils
              vulkan-loader
              vulkan-validation-layers
              mesa
              libGL
            ];

            shellHook = ''
              export BROWSER="${pkgs.chromium}/bin/chromium"
              export DEFAULT_BROWSER="${pkgs.chromium}/bin/chromium"
              export VK_LAYER_PATH="${pkgs.vulkan-validation-layers}/share/vulkan/explicit_layer.d"
              export VK_ICD_FILENAMES="${pkgs.mesa.drivers}/share/vulkan/icd.d/intel_icd.x86_64.json:${pkgs.mesa.drivers}/share/vulkan/icd.d/radeon_icd.x86_64.json"
              export RUST_LOG=debug
              export ZED_LOG=debug

              # Create xdg-open wrapper
              WRAP_DIR=$(mktemp -d)
              cat > "$WRAP_DIR/xdg-open" << 'XDGEOF'
              #!/bin/sh
              URL="$1"
              case "$URL" in
                http://*|https://*|www.*)
                  exec "${pkgs.chromium}/bin/chromium" "$URL" &
                  ;;
                *)
                  exec ${pkgs.xdg-utils}/bin/xdg-open "$@"
                  ;;
              esac
              XDGEOF
              chmod +x "$WRAP_DIR/xdg-open"
              export PATH="$WRAP_DIR:$PATH"

              alias zed="${pkgs.zed-editor}/bin/zeditor --foreground"

              echo "========================================="
              echo "Zed VERBOSE mode (foreground with debug logs)"
              echo "========================================="
              echo "GPU/Vulkan support enabled"
              echo "xdg-open wrapper active - links will open in Chromium"
              echo "Run: zed [path]"

              trap "rm -rf $WRAP_DIR" EXIT
            '';
          };
        };
      }
    );
}
