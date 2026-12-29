import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';
import 'package:hahanote_app/config/app_config.dart';
import 'package:hahanote_app/constants/cons.dart' show Cons;
import 'package:hahanote_app/db/entity/repo_entity.dart';
import 'package:hahanote_app/hahanote_lib_sync/app.dart';
import 'package:hahanote_app/hahanote_lib_sync/exception/exception.dart';
import 'package:hahanote_app/hahanote_lib_sync/storage/files/file_path.dart';
import 'package:hahanote_app/hahanote_lib_sync/storage/repo/repo.dart';
import 'package:hahanote_app/hahanote_lib_sync/time/time_data.dart';
import 'package:hahanote_app/hahanote_lib_sync/utils.dart';
import 'package:hahanote_app/widget/sort_dialog.dart';

import '../ui/app_theme.dart';

const _TAG = "db.dart";

// box名字
// 文件名会强制转成全小写，所以不要用驼峰，用 my_box 这种格式
const _boxApp = "app";
// other boxes if have
// const _boxOther = "other";

abstract class Db {
  static final List<String> _boxes = [_boxApp];

  static bool inited = false;

  static Future<void> init({bool reset = false}) async {
    if(inited) {
      return;
    }

    inited = true;
  }

  /// [sortByDate] if true, sort by last update time desc
  static Future<List<RepoEntity>> getRepos({bool sortByDate = false}) async {
    final repos = AppConfig.getConfig().repos.toList();

    if(repos.isEmpty) {
      return repos;
    }

    // sortByDate
    if(sortByDate) {
      repos.sort((a, b) {
        return b.lastUpdate.utcMs - a.lastUpdate.utcMs;
      });
    }

    return repos;
  }

  static Future<void> updateRepos(List<RepoEntity> repos) async {
    await AppConfig.update((it) async {
      it.repos = repos;
    });
  }

  static String _genId() => randomString(32);


  static Future<RepoEntity?> getRepo(String repoId, {List<RepoEntity>? provideRepos}) async {
    if(repoId.isEmpty) return null;

    final repos = provideRepos ?? await getRepos();
    for(final r in repos) {
      if(r.id == repoId) {
        return r;
      }
    }

    return null;
  }


  static Future<RepoEntity?> getRepoByPath(String path, {List<RepoEntity>? provideRepos}) async {
    if(path.isEmpty) return null;

    final repos = provideRepos ?? await getRepos();
    for(final r in repos) {
      if(r.path == path) {
        return r;
      }
    }

    return null;
  }

  static Future<RepoEntity?> getOpenedRepo() async {
    final String? repoPath = AppConfig.getConfig().openedRepo;
    if(repoPath == null || repoPath.isEmpty) {
      return null;
    }

    return getRepoByPath(repoPath);
  }

  static Future<void> setOpenedRepoThenTouchAndUpdateLastOpenedPageToRepo(String path) async {
    // 存的时候一律unix style
    await AppConfig.update((it) async => it.openedRepo = FilePath.fromString(path).toUnixPathStr());

    await touchRepoByPath(path);

    // 设置完仓库后，把初始启动页设为仓库页面 (fix 打开仓库后没显示仓库页面，而是停留在新建仓库和仓库列表页面）
    await setLastOpenedPage(Cons.homePageCodeRepo);
  }

  static Future<void> touchRepoByPath(String path) async {
    final repo = await getRepoByPath(path);
    if(repo != null) {
      await updateRepo(repo);
    }
  }

  static Future<void> delOpenedRepo() async {
    await AppConfig.update((it) async => it.openedRepo = null);
  }


  /// [touch] if ture, update repo last used time
  static Future<RepoEntity?> getIfOpenedRepoGood({
    bool touch = true,
    Future<void> Function(RepoEntity, String err)? openRepoFailedHandler
  }) async {
    final repoEntity = await getOpenedRepo();
    if(repoEntity == null) {
      return null;
    }

    // 更新仓库最后使用时间
    if(touch) {
      await updateRepo(repoEntity);
    }

    try {
      final repo = await Repo.open(repoEntity.path);
      repo.path;
      return repoEntity;
    }catch(e) {
      App.logger.debug(_TAG, "open repo failed: repo path=${repoEntity.path}, err=$e");

      await openRepoFailedHandler?.call(repoEntity, e.toString());
      // 解除无法打开的仓库，下次就直接查出null，省得try open了
      // 好像没必要清？
      // final box = await _getBox();
      // await box.delete(_keyOpenedRepo);

      return null;
    }
  }

  static Future<void> saveRepo(
    RepoEntity repo, {
    List<RepoEntity>? provideRepos,
    bool throwIfPathAlreadyExists = true
  }) async {
    final repos = provideRepos ?? await getRepos();
    if(repo.id.isEmpty) {
      repo.id = _genId();
    }

    // 应该永远不会发生，除非重复添加从db读取出来的仓库还没更新id
    if((await getRepo(repo.id, provideRepos: repos)) != null) {
      throw AppException("repo id already exists: ${repo.id}, err code: 15413989");
    }

    if(repo.path.isEmpty) {
      throw AppException("repo path is empty, err code: 11815532");
    }

    // x 废弃）存储前先把路径规范化一下，会在路径分隔符转换成当前系统的格式，且移除末尾分隔符
    // x 例如：C:/abc\abc，和C:\abc\abc/，都会转换成  C:\abc\abc，
    // 但是不能百分百防止重复路径被存入数据库：因为盘符和路径的大小写会保持不变，例如 c:/aBc\abc，转换后会变成c:\aBc\abc
    // 存储的文字路径，强制转换为unix字符串，统一格式，使用时若有必要，可再用FilePath.fromString转回来，不过实际上windows也支持/分隔的路径，因此一般不用特殊处理
    repo.path = FilePath.fromString(repo.path).toUnixPathStr();

    if(repo.path.isEmpty) {
      throw AppException("repo path is empty, err code: 17826616");
    }

    final existedRepo = await getRepoByPath(repo.path, provideRepos: repos);
    if(existedRepo != null) {
      if(throwIfPathAlreadyExists) {
        throw AppException("repo path already exists: ${repo.path}, err code: 15440814");
      }

      // 若不抛异常，就更新已经存在的仓库的最后更新时间
      existedRepo.lastUpdate = TimeData.now();
    }else {
      // 不存在相同路径的仓库，添加
      repos.add(repo);
    }

    await updateRepos(repos);
  }

  static Future<void> updateRepo(RepoEntity repo, {List<RepoEntity>? provideRepos}) async {
    if(repo.id.isEmpty) {
      throw AppException("repo id is empty, err code: 17505982");
    }

    if(repo.path.isEmpty) {
      throw AppException("repo path is empty, err code: 17798258");
    }

    final repos = provideRepos ?? await getRepos();
    if(await getRepo(repo.id, provideRepos: repos) == null) {
      throw AppException("repo doesn't exist: ${repo.id}, err code: 18682451");
    }

    // 必须根据路径删除，若根据id删除，假设两个仓库路径相同，id不同，更新后会仓库会重复
    await delRepoByPath(repo, provideRepos: repos, save: false);
    repo.lastUpdate = TimeData.now();
    repos.add(repo);

    await updateRepos(repos);
  }

  static Future<void> saveOrUpdateRepo(RepoEntity repo) async {
    if(repo.id.isEmpty) {
      await saveRepo(repo);
    }else {
      await updateRepo(repo);
    }
  }

  static Future<void> delRepoById(RepoEntity repo, {List<RepoEntity>? provideRepos, bool save = true}) async {
    await delRepoByPredication(
      provideRepos: provideRepos,
      save: save,
      predicate: (r) => r.id == repo.id
    );
  }

  static Future<void> delRepoByPredication({
    List<RepoEntity>? provideRepos,
    bool save = true,
    required bool Function(RepoEntity) predicate
  }) async {
    final repos = provideRepos ?? await getRepos();
    try {
      repos.removeWhere((r) => predicate(r));
      if(save) {
        await updateRepos(repos);
      }
    }catch(e) {
      App.logger.debug(_TAG, "delRepoByPredication err: $e");
    }
  }

  static Future<void> delRepoByPath(RepoEntity repo, {List<RepoEntity>? provideRepos, bool save = true}) async {
    await delRepoByPredication(
      provideRepos: provideRepos,
      save: save,
      predicate: (r) => r.path == repo.path
    );
  }

  static Future<void> setLastOpenedPage(int? pageCode) async {
    await AppConfig.update((it) async => it.lastHomePage = pageCode);
  }

  static Future<int?> getLastOpenedPage() async {
    return AppConfig.getConfig().lastHomePage;
  }

  static String _themeModeToStr(ThemeMode themeMode) {
    if(themeMode == ThemeMode.dark) {
      return "dark";
    }else if(themeMode == ThemeMode.light) {
      return "light";
    }else {
      return "system";
    }
  }

  static ThemeMode? _themeModeFromStr(String? themeModeStr) {
    if(themeModeStr == null) {
      return null;
    }

    if(themeModeStr == "dark") {
      return ThemeMode.dark;
    }else if(themeModeStr == "light") {
      return ThemeMode.light;
    }else {
      return ThemeMode.system;
    }
  }

  static FlexScheme? _colorSchemeFromStr(String? str) {
    if(str == null || str.isEmpty) {
      return null;
    }

    for(final i in FlexScheme.values) {
      if(i.name == str) {
        return i;
      }
    }

    return null;
  }

  static Future<ThemeMode> getThemeMode({ThemeMode defaultValue = AppTheme.defaultThemeMode}) async {
    return _themeModeFromStr(AppConfig.getConfig().themeMode) ?? defaultValue;
  }

  static Future<void> setThemeMode(ThemeMode themeMode) async {
    await AppConfig.update((it) async => it.themeMode = _themeModeToStr(themeMode));
  }

  static Future<FlexScheme> getColorScheme({FlexScheme defaultValue = AppTheme.defaultColorScheme}) async {
    return _colorSchemeFromStr(AppConfig.getConfig().colorScheme) ?? defaultValue;
  }

  static Future<void> setColorScheme(FlexScheme value) async {
    await AppConfig.update((it) async => it.colorScheme = value.name);
  }

  static Future<void> saveRepoThenSetOpened(
    RepoEntity repo, {
    List<RepoEntity>? provideRepos,
    bool throwIfPathAlreadyExists = false
  }) async {
    final repos = provideRepos ?? await getRepos();

    // 先后顺序不能变，因为 saveRepo时会修改id和规范化path
    await saveRepo(
      repo,
      provideRepos: repos,
      throwIfPathAlreadyExists: throwIfPathAlreadyExists
    );

    await setOpenedRepoThenTouchAndUpdateLastOpenedPageToRepo(repo.path);
  }

  static Future<void> setFilesLastPath(String? path) async {
    await AppConfig.update((it) async => it.filesPageLastPath = path);
  }

  static Future<String?> getFilesLastPage() async {
    return AppConfig.getConfig().filesPageLastPath;
  }

  static Future<SortRule> getGlobalSort() async {
    return AppConfig.getConfig().filesPageGlobalSort ?? SortRule.defaultValue;
  }

  static Future<void> setGlobalSort(SortRule value) async {
    await AppConfig.update((it) async => it.filesPageGlobalSort = value);
  }

  // 返回 map：key=path，value=sort对象的json 字符串
  static Future<Map<String, SortRule>> getSortMap() async {
    return Map.from(AppConfig.getConfig().filesPageSortMap);
  }

  static Future<SortRule> getSortByPath(String path) async {
    final map = await getSortMap();
    final resultByPath = map[path];
    if(resultByPath != null) {
      return resultByPath;
    }

    return await getGlobalSort();
  }

  static Future<void> setSortByPath(String path, final SortRule? value) async {
    final map = await getSortMap();
    // 等于 null，则从map删除；否则添加到map
    if(value == null) {
      if(map.remove(path) != null) {
        // 删除成功则保存
        await AppConfig.update((it) async => it.filesPageSortMap = map);
      }
    }else {
      map[path] = value;
      await AppConfig.update((it) async => it.filesPageSortMap = map);
    }
  }

  static Future<void> saveEditorFontSize(double fontSize) async {
    await AppConfig.update((it) async => it.editorFontSize = fontSize);

  }

  static Future<double> getEditorFontSize() async {
    return AppConfig.getConfig().editorFontSize;
  }


  static Future<void> saveMarkdownPreviewerFontSize(double fontSize) async {
    await AppConfig.update((it) async => it.markdownPreviewerFontSize = fontSize);
  }

  static Future<double> getMarkdownPreviewerFontSize() async {
    return AppConfig.getConfig().markdownPreviewerFontSize;

  }

  static Future<void> saveDiffViewFontSize(double fontSize) async {
    await AppConfig.update((it) async => it.diffViewFontSize = fontSize);
  }

  static Future<double> getDiffViewFontSize() async {
    return AppConfig.getConfig().diffViewFontSize;
  }


  static Future<void> saveFileLastEditPos(final FilePath filePath, final TextSelection? pos) async {
    final openedRepo = await Db.getOpenedRepo();
    if(openedRepo == null) {
      return;
    }
    // 更新最后打开文件到仓库entity的列表，并且记住最后滚动位置
    // keepLastPos: pos == null 的作用：如果当前传入的pos为null，则尝试保持上次的位置信息
    openedRepo.addPathToRecentFiles(FilePos.fromCodeLineSelection(filePath.toUnixPathStr(), pos), keepLastPos: pos == null);
    await Db.updateRepo(openedRepo);
  }

}
