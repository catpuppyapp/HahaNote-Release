import 'dart:io';

import 'package:hahanote_app/config/portable.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path/path.dart' as p;

import '../hahanote_lib_sync/app.dart';
import 'fs.dart';

const _TAG = "app_version_migrator.dart";

bool appVersionUpdated = false;

Future<void> updateAppVerAndMigrateIfNeeded() async {
  final appDataDirPath = await Fs.getAppDataDirPath();
  final appVerFile = File(p.join(appDataDirPath, "AppVer"));
  var oldAppVer = 0;
  try {
    oldAppVer = int.tryParse(appVerFile.readAsStringSync()) ?? 0;
  }catch(e) {
    oldAppVer = 0;
    App.logger.debug(_TAG, "updateAppVerAndMigrateIfNeeded: will assume former app version is 0, since read appVer file err: $e");
  }

  final newVersion = (await PackageInfo.fromPlatform()).buildNumber;
  appVersionUpdated = "$oldAppVer" != newVersion;

  // do migrate if needed, the migrations should be 'Idempotent'
  // to avoid restore to got an error
  // 执行迁移，迁移应幂等，避免中断执行又恢复时出错
  // if(oldAppVer < 21) {
  //   try {
  //     await _migrateAnyVersionTo21();
  //   }catch(e, st) {
  //     // 捕获错误，避免应用无法启动，配置丢失好过无法启动
  //     App.logger.debug(_TAG, "updateAppVerAndMigrateIfNeeded: migrate any version to 21 failed, err: $e\n$st");
  //   }
  // }

  // write new version back to the file after migrations finished
  appVerFile.writeAsStringSync(newVersion);
}

@Deprecated("放弃迁移了，因为微软app有沙盒，若迁移，从github下载的和微软商店安卓的app会不能完全共享同一个目录，导致配置不一致，ai说应用商店下载的能读取原本的数据，但是若有修改，会写到沙盒")
Future<void> _migrateAnyVersionTo21() async {
  // 若是portable模式，数据存在exe目录，无需迁移，所以这里直接返回，
  // 等用户什么时候改用非portable模式了，
  // 再迁移配置目录(之前存储在我的文档，现在迁移到AppData/Roaming下)
  if(isPortableMode) {
    return;
  }

  // app version 21 迁移了应用目录
  final oldAppDataDirPath = await Fs.getOldAppDataDirPath();
  final oldAppDataDir = Directory(oldAppDataDirPath);
  if(!oldAppDataDir.existsSync()) {
    return;
  }

  final migratedIndicatorFile = File(p.join(oldAppDataDirPath, "migrated"));
  if(migratedIndicatorFile.existsSync()) {
    return;
  }

  final newAppDataDirPath = await Fs.getAppDataDirPath();

  // if not check, will throw an error when old and new paths are the same
  if(oldAppDataDirPath == newAppDataDirPath) {
    return;
  }

  await Fs.copyOrMovePath(
    oldAppDataDirPath,
    Directory(newAppDataDirPath).parent.absolute.path,
    isCopy: true, // set to true，迁移完成后统一删除，若false，会拷一个删一个
    useCopyThenDelInsteadOfRename: true,
    existsTargetFileHandler: (srcPath, targetPath) async {
      // return false means merge dirs,
      // 会覆盖已存在文件，若目录存在，
      // 会用源目录文件覆盖目标目录中已存在文件，
      // 和windows的文件夹合并策略一致
      return false;
    }
  );

  // delete old dir
  // delete is not a good idea, use create a file indicate migrated instead
  // oldAppDataDir.deleteSync(recursive: true);

  migratedIndicatorFile.writeAsStringSync(newAppDataDirPath);
}
