pushd ..
flutter build linux --release
popd build_script

pushd ../../hahanote_editor_src/dev_scripts
.\build.sh
popd

toolsDir = "../build/linux/x64/release/tools"
mkdir -p "$toolsDir"
cp -f "../../hahanote_editor_src/src-tauri/target/release/hahanote_editor" "$toolsDir/hahanote_editor"


# echo "../build/linux/x64/release"
