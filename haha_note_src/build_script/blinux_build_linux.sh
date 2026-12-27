set -e

pushd ..
flutter build linux --release
popd

pushd ../../hahanote_editor_src/dev_scripts
chmod +x ./build.sh
./build.sh
popd

toolsDir="../build/linux/x64/release/bundle/tools"
mkdir -p "$toolsDir"
cp -f "../../hahanote_editor_src/src-tauri/target/release/hahanote_editor" "$toolsDir/hahanote_editor"


# echo "../build/linux/x64/release"
