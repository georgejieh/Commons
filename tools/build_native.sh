#!/usr/bin/env bash
# Builds the native search library in release and copies it to native/bin/, where
# native_search.gdextension loads it from: search_gd.dll on Windows, libsearch_gd.so on
# Linux. With --windows on Linux it also cross-builds the Windows library with MinGW-w64,
# which needs the x86_64-pc-windows-gnu Rust target and x86_64-w64-mingw32-gcc. With
# --glibc VERSION on Linux it links the Linux library against that glibc version, so that it
# loads on systems as old as the engine's own Linux build does; this needs cargo-zigbuild.
#
#   bash tools/build_native.sh [--windows] [--glibc VERSION]
#
# Cargo is taken from PATH, or from CARGO_HOME/bin when CARGO_HOME is set.
set -euo pipefail
cd "$(dirname "$0")/.."

windows_target="x86_64-pc-windows-gnu"
mingw_linker="x86_64-w64-mingw32-gcc"
linux_target="x86_64-unknown-linux-gnu"
usage="Usage: bash tools/build_native.sh [--windows] [--glibc VERSION]"
cross_windows=false
glibc=""
while [ $# -gt 0 ]; do
	case "$1" in
		--windows) cross_windows=true ;;
		--glibc)
			glibc="${2:-}"
			if [ -z "$glibc" ]; then
				echo "--glibc needs a version. $usage" >&2
				exit 2
			fi
			shift
			;;
		*)
			echo "Unknown option: $1. $usage" >&2
			exit 2
			;;
	esac
	shift
done

if ! command -v cargo > /dev/null && [ -n "${CARGO_HOME:-}" ]; then
	cargo_home="$CARGO_HOME"
	# A Windows path such as D:/Tools/cargo holds a colon, which would split PATH.
	if command -v cygpath > /dev/null; then
		cargo_home="$(cygpath -u "$cargo_home")"
	fi
	PATH="$cargo_home/bin:$PATH"
fi
if ! command -v cargo > /dev/null; then
	echo "cargo was not found. Install Rust from https://rustup.rs, or put cargo on PATH" \
		"or set CARGO_HOME (and RUSTUP_HOME) to the toolchain's folders." >&2
	exit 1
fi

case "$(uname -s)" in
	MINGW* | MSYS* | CYGWIN*) host_library="search_gd.dll" ;;
	Linux) host_library="libsearch_gd.so" ;;
	*)
		echo "The native search builds on Windows and Linux only, not on $(uname -s)." >&2
		exit 1
		;;
esac

mkdir -p native/bin
if [ -n "$glibc" ] && [ "$host_library" = "libsearch_gd.so" ]; then
	cargo zigbuild --release -p search_gd --manifest-path native/Cargo.toml \
		--target "$linux_target.$glibc"
	cp "native/target/$linux_target/release/$host_library" native/bin/
else
	cargo build --release -p search_gd --manifest-path native/Cargo.toml
	cp "native/target/release/$host_library" native/bin/
fi
echo "Built native/bin/$host_library"
if [ "$host_library" = "libsearch_gd.so" ] && command -v objdump > /dev/null; then
	# The newest glibc symbol the library binds is the oldest glibc a player can have.
	newest="$(objdump -T "native/bin/$host_library" | grep -o 'GLIBC_[0-9.]*' | sort -uV | tail -n 1)"
	echo "native/bin/$host_library needs ${newest:-no versioned glibc symbol}"
	if [ -n "$glibc" ] && [ -n "$newest" ] \
		&& [ "$(printf '%s\n' "GLIBC_$glibc" "$newest" | sort -V | tail -n 1)" != "GLIBC_$glibc" ]; then
		echo "native/bin/$host_library needs a newer glibc than $glibc." >&2
		exit 1
	fi
fi

if [ "$cross_windows" = true ] && [ "$host_library" != "search_gd.dll" ]; then
	if ! command -v "$mingw_linker" > /dev/null; then
		echo "$mingw_linker was not found; --windows needs MinGW-w64" \
			"(the gcc-mingw-w64-x86-64 package on Debian and Ubuntu)." >&2
		exit 1
	fi
	export CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER="$mingw_linker"
	cargo build --release -p search_gd --manifest-path native/Cargo.toml --target "$windows_target"
	library="native/target/$windows_target/release/search_gd.dll"
	# A player's Windows has no MinGW runtime, so the library must not load one.
	objdump="x86_64-w64-mingw32-objdump"
	if command -v "$objdump" > /dev/null \
		&& "$objdump" -p "$library" | grep -iE 'DLL Name: (libgcc|libwinpthread|libstdc)'; then
		echo "$library loads a MinGW runtime library, which players do not have." >&2
		exit 1
	fi
	cp "$library" native/bin/
	echo "Built native/bin/search_gd.dll"
fi
