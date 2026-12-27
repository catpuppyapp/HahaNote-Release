.\bwin_build_windows.ps1

pushd ..
dart run msix:create
popd

echo ""
echo "explorer ..\build\windows\x64\runner\Release"
