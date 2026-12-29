import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hahanote_app/db/entity/repo_entity.dart';
import 'package:hahanote_app/ext/iterable_ext.dart';
import 'package:hahanote_app/hahanote_lib_sync/app.dart';
import 'package:hahanote_app/hahanote_lib_sync/exception/exception.dart';
import 'package:hahanote_app/hahanote_lib_sync/serialization/json.dart';
import 'package:hahanote_app/hahanote_lib_sync/storage/utils.dart';
import 'package:hahanote_app/hahanote_lib_sync/sync_config.dart';
import 'package:hahanote_app/i18n/strings.g.dart';
import 'package:hahanote_app/native_util/open_file.dart';
import 'package:hahanote_app/util/util.dart';
import 'package:hahanote_app/widget/sort_dialog.dart';

import '../ui/ui.dart';
import '../util/fs.dart';
import 'display_mode.dart';
import 'language_util.dart';

part 'app_config.g.dart';

const _TAG = "app_config.dart";


AppConfig? _config;
bool _inited = false;
Timer? _saveTimer;

@myJsonSerializable
class AppConfig {
  SyncConfig syncConfig;

  String textEditorPackageName;
  // String textEditorPackageNameOnAndroid;
  // String textEditorPackageNameOnPc;

  String language;

  bool showLineNumInDiffView;

  // 判断是否是初次使用
  bool isFirstUse;
  bool neverShowLineNumIncorrectNoteInDiffView;
  bool neverShowBlankLinesMayBeIgnoredInDiffView;

  bool showRepoDataDirInFiles;
  bool openAfterCreatingTheFile;
  bool openAfterCreatingTheFolder;

  // pc端使用此变量决定打开editor时是否默认打开预览面板
  bool editorPreviewEnabled;
  bool editorSoftWrapEnabled;
  bool editorLineNumEnabled;
  double windowWidth;
  double windowHeight;
  bool windowMaximized;
  int displayMode;

  List<RepoEntity> repos;
  // 最后打开的仓库的路径，注意是路径，不是id，因为路径既能当id用，又是一个有效信息，可用来打开仓库，而id只能用来找仓库
  String? openedRepo;
  int? lastHomePage;
  String? themeMode;
  String? colorScheme;
  String? filesPageLastPath;

  // 全局排序模式
  SortRule? filesPageGlobalSort;
  // 指定目录排序模式
  // Map，key是unix style路径，value是sort对象
  Map<String, SortRule> filesPageSortMap;
  double editorFontSize;
  double markdownPreviewerFontSize;
  double diffViewFontSize;

  AppConfig({
    SyncConfig? syncConfig,
    this.textEditorPackageName = "",  //默认值空，之前是自动在支持的编辑器里逐个尝试，后来使用code_forge后，空代表hhnote内置编辑器

    // 不同平台完全可用同一变量名啊
    // this.textEditorPackageNameOnAndroid = "",  //默认值空，之前是自动在支持的编辑器里逐个尝试，后来使用code_forge后，空代表hhnote内置编辑器
    // this.textEditorPackageNameOnPc = "",

    this.language = "",  // 空，auto，自动检测设备语言
    this.showLineNumInDiffView = false,
    this.isFirstUse = true,
    this.neverShowLineNumIncorrectNoteInDiffView = true,
    this.neverShowBlankLinesMayBeIgnoredInDiffView = true,
    this.showRepoDataDirInFiles = false,
    this.editorPreviewEnabled = false,
    this.editorSoftWrapEnabled = false,  // large file may take performance issue if enabled
    this.editorLineNumEnabled = false,
    this.windowWidth = 1000,
    this.windowHeight = 700,
    this.windowMaximized = false,
    this.displayMode = DisplayMode.auto,
    this.openAfterCreatingTheFile = true,
    this.openAfterCreatingTheFolder = true,
    List<RepoEntity>? repos,
    this.openedRepo,
    this.lastHomePage,
    this.themeMode,
    this.colorScheme,
    this.filesPageLastPath,
    this.filesPageGlobalSort,
    Map<String, SortRule>? filesPageSortMap,
    this.editorFontSize = UI.editorFontSizeDefault,
    this.markdownPreviewerFontSize = UI.markdownPreviewerFontSizeDefault,
    this.diffViewFontSize = UI.diffViewFontSizeDefault,
  }) :  repos = repos ?? [],
        filesPageSortMap = filesPageSortMap ?? {},
        syncConfig = syncConfig ?? SyncConfig();


  factory AppConfig.fromJson(Map<String, dynamic> json) => _$AppConfigFromJson(json);

  Map<String, dynamic> toJson() => _$AppConfigToJson(this);

  static Future<void> init() async {
    if(_inited) {
      return;
    }

    _inited = true;

    await setConfig(await _readFromFile(), save: false);
  }

  static Future<AppConfig> _readFromFile() async {
    try {
      return AppConfig.fromJson(jsonDecode(await (await _getConfigFile()).readAsString()));
    }catch(e, st) {
      App.logger.warn(_TAG, "load config failed, will create one.\n$e\n$st");
      return AppConfig();
    }
  }

  static Future<File> _getConfigFile() async {
    return await getFileAndMakeSureParentDirExist(await Fs.getAppConfigPath());
  }

  // 这个只读，不要改，若改，使用update
  static AppConfig getConfig() {
    return _config!;
  }

  static Future<void> setConfig(AppConfig config, {required bool save}) async {
    // 设置底层同步库
    await SyncConfig.setConfig(config.syncConfig, save: save);

    // 设置当前库
    _config = config;

    // 写入文件
    if(save) {
      // 防抖
      _saveTimer?.cancel();

      _saveTimer = Timer(const Duration(seconds: 1), () async {
        try {
          await (await _getConfigFile()).writeAsString(jsonEncode(config.toJson()));
        }catch(e, st) {
          App.logger.warn(_TAG, "save config failed.\n$e\n$st");
        }
      });
    }
  }

  /// 使用方法：
  /// await update((config) {
  ///   config.abc = 123;
  /// });
  /// // when await returned, settings will be updated
  static Future<void> update(Future<void> Function(AppConfig) handler) async {
    final copied = _config?.copy();
    if(copied == null) {
      App.logger.debug(_TAG, "update settings failed, config is null");
      throw AppException("config is null");
    }

    await handler(copied);

    // 更新实例
    await setConfig(copied, save: true);
  }

  AppConfig copy() {
    return AppConfig.fromJson(jsonDecode(jsonEncode(this)));
  }

  String getTextOfTextEditorPackageName() {
    return _getNameOfEditor(
      isPcPlatform() ? NativeOpenFile.supportedPcEditors : NativeOpenFile.supportedAndroidEditors,
      textEditorPackageName,
    );
  }

  String _getNameOfEditor(List<AppInfoAndLink> editors, String target) {
    final found = editors.firstWhereOrNull((it) => it.packageName == target);
    if(found != null) {
      return found.name;
    }

    return t.builtIn;
  }

  String getCurLanguageCode() {
    return language.isEmpty ? LanguageUtil.langCodeAuto : language;
  }


  String getCurDisplayModeText() {
    return DisplayMode.toText(displayMode);
  }
}
