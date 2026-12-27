pushd ..
flutter build windows --release
popd
pushd ..\..\hahanote_editor_src\dev_scripts
.\build.ps1
popd

$toolsDir = "..\build\windows\x64\runner\Release\tools"
New-Item -ItemType Directory -Path $toolsDir -Force
Copy-Item "..\..\hahanote_editor_src\src-tauri\target\release\hahanote_editor.exe" "$toolsDir\hahanote_editor.exe" -Force
# echo "explorer ..\build\windows\x64\runner\Release"
