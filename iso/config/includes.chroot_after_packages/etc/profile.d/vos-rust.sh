# shellcheck shell=sh
# Herramientas de Rust del usuario (cargo, rustc, rustfmt, clippy).
case ":$PATH:" in
    *":$HOME/.cargo/bin:"*) ;;
    *) PATH="$HOME/.cargo/bin:$PATH" ;;
esac
export PATH
