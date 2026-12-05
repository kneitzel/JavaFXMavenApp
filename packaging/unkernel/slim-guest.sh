# The sample uses JavaFX controls and FXML. Keep the WebView and media libraries
# in the full bundle for applications that use those APIs.
trim_javafx() {
    local app_image=$1 app_name=$2
    sed -i '/^app\.classpath=\$APPDIR\/\(javafx-web\|javafx-media\|jdk-jsobject\)-/d' \
        "$app_image/lib/app/$app_name.cfg"
    rm -f -- "$app_image/lib/app/"{javafx-web,javafx-media,jdk-jsobject}-*.jar
}

trim_runtime() {
    local app_image=$1 runtime="$1/lib/runtime-slim"
    "$JAVA_HOME/bin/jlink" --strip-debug --no-header-files --no-man-pages \
        --add-modules java.desktop,java.logging,java.management,java.scripting,jdk.unsupported \
        --output "$runtime"
    rm -rf -- "$app_image/lib/runtime"
    mv -- "$runtime" "$app_image/lib/runtime"
}

trim_guest_utilities() {
    local root=$1
    # Debian's application dependencies and its unkernel init remain installed.
    mknod -m 666 "$root/dev/null" c 1 3
    chroot "$root" env DEBIAN_FRONTEND=noninteractive apt-get -o Dpkg::Use-Pty=0 \
        purge -y htop less tmux unzip vim-tiny wget
    rm -- "$root/dev/null"
}
