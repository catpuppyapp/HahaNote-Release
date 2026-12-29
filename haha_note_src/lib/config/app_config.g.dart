// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_config.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

AppConfig _$AppConfigFromJson(Map<String, dynamic> json) => AppConfig(
  syncConfig: json['syncConfig'] == null
      ? null
      : SyncConfig.fromJson(json['syncConfig'] as Map<String, dynamic>),
  textEditorPackageName: json['textEditorPackageName'] as String? ?? "",
  language: json['language'] as String? ?? "",
  showLineNumInDiffView: json['showLineNumInDiffView'] as bool? ?? false,
  isFirstUse: json['isFirstUse'] as bool? ?? true,
  neverShowLineNumIncorrectNoteInDiffView:
      json['neverShowLineNumIncorrectNoteInDiffView'] as bool? ?? true,
  neverShowBlankLinesMayBeIgnoredInDiffView:
      json['neverShowBlankLinesMayBeIgnoredInDiffView'] as bool? ?? true,
  showRepoDataDirInFiles: json['showRepoDataDirInFiles'] as bool? ?? false,
  editorPreviewEnabled: json['editorPreviewEnabled'] as bool? ?? false,
  editorSoftWrapEnabled: json['editorSoftWrapEnabled'] as bool? ?? false,
  editorLineNumEnabled: json['editorLineNumEnabled'] as bool? ?? false,
  windowWidth: (json['windowWidth'] as num?)?.toDouble() ?? 1000,
  windowHeight: (json['windowHeight'] as num?)?.toDouble() ?? 700,
  windowMaximized: json['windowMaximized'] as bool? ?? false,
  displayMode: (json['displayMode'] as num?)?.toInt() ?? DisplayMode.auto,
  openAfterCreatingTheFile: json['openAfterCreatingTheFile'] as bool? ?? true,
  openAfterCreatingTheFolder:
      json['openAfterCreatingTheFolder'] as bool? ?? true,
  repos: (json['repos'] as List<dynamic>?)
      ?.map((e) => RepoEntity.fromJson(e as Map<String, dynamic>))
      .toList(),
  openedRepo: json['openedRepo'] as String?,
  lastHomePage: (json['lastHomePage'] as num?)?.toInt(),
  themeMode: json['themeMode'] as String?,
  colorScheme: json['colorScheme'] as String?,
  filesPageLastPath: json['filesPageLastPath'] as String?,
  filesPageGlobalSort: json['filesPageGlobalSort'] == null
      ? null
      : SortRule.fromJson(json['filesPageGlobalSort'] as Map<String, dynamic>),
  filesPageSortMap: (json['filesPageSortMap'] as Map<String, dynamic>?)?.map(
    (k, e) => MapEntry(k, SortRule.fromJson(e as Map<String, dynamic>)),
  ),
  editorFontSize:
      (json['editorFontSize'] as num?)?.toDouble() ?? UI.editorFontSizeDefault,
  markdownPreviewerFontSize:
      (json['markdownPreviewerFontSize'] as num?)?.toDouble() ??
      UI.markdownPreviewerFontSizeDefault,
  diffViewFontSize:
      (json['diffViewFontSize'] as num?)?.toDouble() ??
      UI.diffViewFontSizeDefault,
);

Map<String, dynamic> _$AppConfigToJson(AppConfig instance) => <String, dynamic>{
  'syncConfig': instance.syncConfig.toJson(),
  'textEditorPackageName': instance.textEditorPackageName,
  'language': instance.language,
  'showLineNumInDiffView': instance.showLineNumInDiffView,
  'isFirstUse': instance.isFirstUse,
  'neverShowLineNumIncorrectNoteInDiffView':
      instance.neverShowLineNumIncorrectNoteInDiffView,
  'neverShowBlankLinesMayBeIgnoredInDiffView':
      instance.neverShowBlankLinesMayBeIgnoredInDiffView,
  'showRepoDataDirInFiles': instance.showRepoDataDirInFiles,
  'openAfterCreatingTheFile': instance.openAfterCreatingTheFile,
  'openAfterCreatingTheFolder': instance.openAfterCreatingTheFolder,
  'editorPreviewEnabled': instance.editorPreviewEnabled,
  'editorSoftWrapEnabled': instance.editorSoftWrapEnabled,
  'editorLineNumEnabled': instance.editorLineNumEnabled,
  'windowWidth': instance.windowWidth,
  'windowHeight': instance.windowHeight,
  'windowMaximized': instance.windowMaximized,
  'displayMode': instance.displayMode,
  'repos': instance.repos.map((e) => e.toJson()).toList(),
  'openedRepo': instance.openedRepo,
  'lastHomePage': instance.lastHomePage,
  'themeMode': instance.themeMode,
  'colorScheme': instance.colorScheme,
  'filesPageLastPath': instance.filesPageLastPath,
  'filesPageGlobalSort': instance.filesPageGlobalSort?.toJson(),
  'filesPageSortMap': instance.filesPageSortMap.map(
    (k, e) => MapEntry(k, e.toJson()),
  ),
  'editorFontSize': instance.editorFontSize,
  'markdownPreviewerFontSize': instance.markdownPreviewerFontSize,
  'diffViewFontSize': instance.diffViewFontSize,
};
