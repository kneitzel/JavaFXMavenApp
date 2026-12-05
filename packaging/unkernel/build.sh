#!/usr/bin/env bash
set -euo pipefail

here=$(cd -- "$(dirname -- "$0")" && pwd)
target=$1
app_name=$2
aot=${3:-false}
slim=${4:-false}
native=${5:-false}
app_jar=${6:-}
main_class=${7:-}

if [[ $slim == true && $aot != true ]]; then
    echo 'Build the compact AOT variant with both -Dunkernel.aot=true and -Dunkernel.slim=true.' >&2
    exit 1
fi

if [[ $(uname -s) != Linux || $(uname -m) != aarch64 || $EUID != 0 ]]; then
    echo 'Build the unkernel profile in the Linux ARM64 builder container from the README.' >&2
    exit 1
fi

app_image="$target/app/$app_name"
if [[ ! -x "$app_image/bin/$app_name" ]]; then
    echo "Missing jpackage launcher: $app_image/bin/$app_name" >&2
    exit 1
fi
if [[ $native == true && ! -x ${GRAALVM_HOME:-}/bin/native-image ]]; then
    echo 'Build the unkernel-native profile in the native-builder container.' >&2
    exit 1
fi

unkernel_version=0.3.0-261202-b033dc7
wland_version=0.1.0-261125-0023837
cache="${XDG_CACHE_HOME:-$HOME/.cache}/javafx-unkernel"
work=$(mktemp -d)
staged=$(mktemp -d "$target/unkernel.XXXXXXXX")
trap 'rm -rf -- "$work" "$staged"' EXIT
mkdir -p "$cache"

fetch() {
    local file=$1 sha256=$2 url=$3
    if [[ ! -f "$cache/$file" ]] || ! printf '%s  %s\n' "$sha256" "$cache/$file" | sha256sum --check --status; then
        curl --fail --location --silent --show-error --retry 3 "$url" -o "$work/$file"
        printf '%s  %s\n' "$sha256" "$work/$file" | sha256sum --check
        mv -f -- "$work/$file" "$cache/$file"
    fi
}

if [[ $native == true ]]; then
    native_jars=("$app_jar")
    # Keep application dependencies and substitute the matched StaticFX/JavaFX set.
    for dependency in "$app_image/lib/app/"*.jar; do
        case ${dependency##*/} in
            "${app_jar##*/}"|javafx-*.jar|jdk-jsobject-*.jar) continue ;;
        esac
        native_jars+=("$dependency")
    done
    while read -r sha256 url; do
        file=${url##*/}
        fetch "$file" "$sha256" "$url"
        native_jars+=("$cache/$file")
    done < "$here/native-dependencies.txt"
    printf -v native_classpath '%s:' "${native_jars[@]}"
    "$GRAALVM_HOME/bin/native-image" --exact-reachability-metadata -march=compatibility \
        -J-Xmx2400m --parallelism=2 "-H:ConfigurationFileDirectories=$here/native" \
        -cp "${native_classpath%:}" -o "$work/javafxapp-native" "$main_class"
fi

fetch "debian-$unkernel_version.erofs" 3287d779063081d036e1e616ef0b41c601736ad46ad778ad048644a26eaa7450 \
    "https://github.com/pithings/unkernel/releases/download/v$unkernel_version/debian.erofs"
fetch "unkernel-$unkernel_version.tgz" 8d080d9446794c444e5a86704781d23e7ce33638c795d2293338a728977a91c3 \
    "https://registry.npmjs.org/unkernel/-/unkernel-$unkernel_version.tgz"
fetch "wland-$wland_version.tgz" a95a2be4ab6b79e758554ffc07b63dd32884b86b6a9d9fdfca289e3309840cc0 \
    "https://registry.npmjs.org/wland/-/wland-$wland_version.tgz"

root="$work/root"
mkdir -p "$root" "$work/unkernel" "$work/wland"
fsck.erofs --extract="$root" --preserve "$cache/debian-$unkernel_version.erofs"

# Set up temporary DNS and devices for apt inside the extracted guest.
mv -- "$root/etc/resolv.conf" "$work/resolv.conf"
cp -- /etc/resolv.conf "$root/etc/resolv.conf"
mknod -m 666 "$root/dev/null" c 1 3
mknod -m 666 "$root/dev/urandom" c 1 9
printf '#!/bin/sh\nexit 101\n' > "$root/usr/sbin/policy-rc.d"
chmod 755 "$root/usr/sbin/policy-rc.d"
chroot "$root" apt-get -o Acquire::Retries=3 update
chroot "$root" env DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 -o Dpkg::Use-Pty=0 \
    install -y --no-install-recommends fonts-dejavu-core libgtk-3-0t64 libxtst6 xwayland
chroot "$root" apt-get clean
rm -rf -- "$root/var/lib/apt/lists"
rm -- "$root/dev/null" "$root/dev/urandom" "$root/usr/sbin/policy-rc.d"
mv -f -- "$work/resolv.conf" "$root/etc/resolv.conf"

mkdir -p "$root/opt/app"
cp -a -- "$app_image/." "$root/opt/app/"
chown -R 0:0 "$root/opt/app"
ln -s -- "/opt/app/bin/$app_name" "$root/opt/javafx-launcher"
install -m 755 -- "$here/launch-javafx" "$root/opt/launch-javafx"
install -m 644 -- "$here/browser-java-options" "$root/opt/app/browser-java-options"
chroot "$root" dpkg-query -W -f='${Package}\t${Version}\n' > "$staged/guest-packages.tsv"

printf '%s\n' javafxapp > "$root/usr/lib/kw-distro"
build_image() {
    local output=$1 image_id
    shift
    image_id=$(cd "$root/opt/app" && find . -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum)
    printf 'javafxapp-%s\n' "${image_id:0:24}" > "$root/usr/lib/kw-image"
    mkfs.erofs -d0 -L kwroot -zzstd,level=6 "$@" "$output" "$root"
    fsck.erofs "$output"
}

train_aot() {
    install -m 644 -- "$here/browser-java-options" "$root/opt/app/browser-java-options"
    rm -f -- "$root/opt/app/startup.aot"
    bash "$here/train-aot.sh" "$root/opt/app" "$app_name" "$1"
}

use_aot() {
    install -m 644 -- "$1/startup.aot" "$root/opt/app/startup.aot"
    printf '%s -XX:AOTMode=on -XX:AOTCache=/opt/app/startup.aot\n' "$(cat "$here/browser-java-options")" \
        > "$root/opt/app/browser-java-options"
}

build_image "$staged/app.erofs"
if [[ $aot == true ]]; then
    mkdir "$staged/cds" "$staged/aot"
    train_aot "$work/training"
    printf '%s -Xshare:on\n' "$(cat "$here/browser-java-options")" > "$root/opt/app/browser-java-options"
    build_image "$staged/cds/app.erofs"
    use_aot "$work/training"
    build_image "$staged/aot/app.erofs"
fi
if [[ $slim == true || $native == true ]]; then
    source "$here/slim-guest.sh"
    trim_guest_utilities "$root"
fi
if [[ $slim == true ]]; then
    mkdir "$staged/slim"
    trim_javafx "$root/opt/app" "$app_name"
    trim_runtime "$root/opt/app"
    train_aot "$work/slim-training"
    use_aot "$work/slim-training"
    chroot "$root" dpkg-query -W -f='${Package}\t${Version}\n' > "$staged/slim/guest-packages.tsv"
    build_image "$staged/slim/app.erofs" -C65536 -Efragments,ztailpacking
fi
if [[ $native == true ]]; then
    mkdir "$staged/native"
    rm -r -- "$root/opt/app"
    rm -- "$root/opt/javafx-launcher"
    install -D -m 755 "$work/javafxapp-native" "$root/opt/app/javafxapp-native"
    chroot "$root" dpkg-query -W -f='${Package}\t${Version}\n' > "$staged/native/guest-packages.tsv"
    build_image "$staged/native/app.erofs" -C65536 -Efragments,ztailpacking
fi

tar -xzf "$cache/unkernel-$unkernel_version.tgz" -C "$work/unkernel" --strip-components=1
tar -xzf "$cache/wland-$wland_version.tgz" -C "$work/wland" --strip-components=1
mkdir -p "$staged/unkernel/_chunks" "$staged/wland"
cp -- "$work/unkernel/dist/web.mjs" "$work/unkernel/dist/unkernel.wasm" "$staged/unkernel/"
cp -- "$work/unkernel/dist/_chunks/"{client,core,rolldown-runtime,vk-host,vk-shader}.mjs "$staged/unkernel/_chunks/"
cp -- "$work/unkernel/"{LICENSE,LICENSE-MIT,THIRD-PARTY.md} "$staged/unkernel/"
cp -- "$work/wland/dist/"{client,clipboard,dnd,engine,input,link-stream,link-ws,present,remote-core,view,wm}.mjs \
    "$work/wland/dist/wland.wasm" "$work/wland/LICENSE" "$staged/wland/"
cp -- "$here/"{index.html,launcher.mjs,style.css} "$staged/"
printf 'unkernel=%s\nwland=%s\n' "$unkernel_version" "$wland_version" > "$staged/versions.txt"
for variant in cds aot slim native; do
    if [[ -d "$staged/$variant" ]]; then
        cp -a -- "$staged/"{index.html,launcher.mjs,style.css,unkernel,wland,versions.txt} "$staged/$variant/"
        if [[ ! -f "$staged/$variant/guest-packages.tsv" ]]; then
            cp -- "$staged/guest-packages.tsv" "$staged/$variant/"
        fi
    fi
done
(
    cd -- "$staged"
    find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
)

chmod 755 "$staged"
rm -rf -- "$target/unkernel"
mv -- "$staged" "$target/unkernel"
