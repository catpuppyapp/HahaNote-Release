import 'dart:async' show TimeoutException, Completer;
import 'dart:convert' show utf8;
import 'dart:io';
import 'dart:math';

import 'package:collection/collection.dart' show DeepCollectionEquality;
import 'package:cryptography_plus/cryptography_plus.dart' show SecureRandom;
import 'package:cryptography_plus/helpers.dart' show randomBytes;
import 'package:hahanote_app/hahanote_lib_sync/exception/exception.dart';
import 'package:hahanote_app/hahanote_lib_sync/storage/repo/sync.dart';
import 'package:hahanote_app/hahanote_lib_sync/storage/utils.dart';


// 伪随机数生成器全局共用一个实例，不容易冲突
// 常见 PRNG 的工作方式是：
// - 初始化实例时，设置内部状态或种子。
// - 每次调用 nextInt() 等方法，推进内部状态并生成下一个随机数。
// - 新建实例则重新初始化状态。
// 所以，如果用同一实例，即使在循环中也不容易发生碰撞，
// 但如果每次都新建，假如新建时间相近或受其他因素影响导致seed一样，这时调用next()得到的值就和上一个实例一样
final appRandomUnsafeInstance = Random();

// 这个调用的native实现，即使每次都调用此函数，也未必会创建新实例，不过还是用单例吧
final appRandomSafeInstance = Random.secure();

// const randomCharCandidates = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
// 禁用大写字母，不然如果创建文件或目录，windows和dropbox都不区分大小写，可能会出错，只要尝试次数足够多，有可能出错，就等于一定会出错，所以必须规避
const randomCharCandidates = 'abcdefghijklmnopqrstuvwxyz0123456789';
const _hexChars = [
  '0',
  '1',
  '2',
  '3',
  '4',
  '5',
  '6',
  '7',
  '8',
  '9',
  'a',
  'b',
  'c',
  'd',
  'e',
  'f'
];


Future<void> createDir(String path) async {
  final dir = Directory(path);
  if (!await dir.exists()) {
    await dir.create(recursive: true);
  }
}

// 好像没用，日后可删
// Future<bool> isDirectoryEmpty(String path) async {
//   final dir = Directory(path);
//   // 目录不存在当作空目录
//   if (!await dir.exists()) return true;
//
//   try {
//     // 只取第一个条目以避免遍历全部
//     await for (final _ in dir.list(recursive: false).take(1)) {
//       return false;
//     }
//
//     return true;
//   } catch (e) {
//     rethrow;
//   }
// }

// int random(int start, int endInclusive) {
//   return start + appRandomInstance.nextInt(endInclusive - start + 1); // start <= n <= end
// }

// must ensure `value` is uint32
// big edian
List<int> intToBytes(int value, int length) {
  // 可能不执行 & 也行？
  // 如果底层是直接截取低8位的话，就行。我不确定，所以&下，保险。
  if(length == 8){
    return [
      0xFF & (value >> 56),
      0xFF & (value >> 48),
      0xFF & (value >> 40),
      0xFF & (value >> 32),
      0xFF & (value >> 24),
      0xFF & (value >> 16),
      0xFF & (value >> 8),
      0xFF & value,
    ];
  }else if(length == 4) {
    return [
      0xFF & (value >> 24),
      0xFF & (value >> 16),
      0xFF & (value >> 8),
      0xFF & value,
    ];
  }else if(length == 2) {
    return [
      0xFF & (value >> 8),
      0xFF & value,
    ];
  }else if(length == 1) {
    return [0xFF & value];
  }

  throw UnsupportedError("unsupported length: $length");
}

int intFromBytes(List<int> bytes, int start, int end) {
  int result = 0;
  for(int i = start; i < end; i++) {
    result = (result << 8) | (bytes[i] & 0xff);
  }

  return result;
}

List<int> randomSalt(int length) {
  return randomBytesSafe(length);
}

List<int> randomBytesSafe(int length) {
  if(length < 1) {
    throw AppException("length must greater than 0, err code: 13187993");
  }

  // 之前是safe，后来safe被标为弃用了，库里注释建议使用defaultRandom
  // cryptography 的继任库 cryptography_plus 只有safe，所以后来又改成safe了
  return randomBytes(length, random: SecureRandom.safe);
  // return randomBytes(length, random: SecureRandom.defaultRandom);
}

// List<int> randomBytes(int length) {
//   final rng = appRandomSafeInstance;
//   final b = <int>[];
//   for (var i = 0; i < length; i++) {
//     b.add(rng.nextInt(256));
//   }
//   return b;
// }


String _genRandomString(Random rand, int length, {String prefix='', String suffix = ''}) {
  StringBuffer sb = StringBuffer(prefix);
  for(var i = 0; i < length; i++) {
    sb.write(randomCharCandidates[rand.nextInt(randomCharCandidates.length)]);
  }

  sb.write(suffix);

  return sb.toString();
}

String randomString(int length, {String prefix='', String suffix = ''}) {
  return _genRandomString(appRandomSafeInstance, length, prefix: prefix, suffix: suffix);
}

String randomStringUnsafeButFaster(int length, {String prefix='', String suffix = ''}) {
  return _genRandomString(appRandomUnsafeInstance, length, prefix: prefix, suffix: suffix);
}

Future<void> writeToFile(String filePath, Stream<List<int>> data) async {
  await writeStreamToFile(File(filePath), data);
}

Stream<T> concatStream<T>(Stream<T> a, Stream<T> b) async* {
  yield* a;
  yield* b;
}

List<int> bigIntToBytes(BigInt value, int length) {
  final bytes = List<int>.filled(length, 0);
  BigInt v = value;
  final ff = BigInt.from(0xff);
  for (int i = length - 1; i >= 0; i--) {
    bytes[i] = (v & ff).toInt();
    v = v >> 8;
  }
  return bytes;
}

BigInt bigIntFromBytes(List<int> bytes, int start, int end) {
  BigInt result = BigInt.zero;
  for(int i = start; i < end; i++) {
    result = (result << 8) | BigInt.from(bytes[i] & 0xff);
  }
  return result;
}


// 这个比较的范围太大了，比如：有可能传进来一个字符串和一个list比较，运行时才会报错
bool _collectionEquals(Object? b1, Object? b2) {
  return const DeepCollectionEquality().equals(b1, b2);
}

bool bytesEquals(List<int> b1, List<int> b2) {
  return _collectionEquals(b1, b2);
}

bool listEquals<T> (List<T> b1, List<T> b2) {
  return _collectionEquals(b1, b2);
}

bool mapEquals<T> (Map<String, dynamic> b1, Map<String, dynamic> b2) {
  return _collectionEquals(b1, b2);
}

// 输入字节数组，返回hex字符串，例如输入[10, 11]，返回ab
String bytesToHex(List<int> bytes) {
  final sb = StringBuffer();
  for(final x in bytes) {
    // 这个代码我也不知道怎么回事，
    // 来自： cryptography 包 的random_bytes.dart文件的 函数 randomBytesAsHexString()
    sb.write(_hexChars[x >> 4]);
    sb.write(_hexChars[0xF & x]);
  }
  return sb.toString();
}

/// 这个是拼接字符串，性能可能差点，但我没实际测试
String bytesToHex_Slow(List<int> bytes) {
  final StringBuffer buffer = StringBuffer();
  for (final byte in bytes) {
    buffer.write(byte.toRadixString(16).padLeft(2, '0'));
  }

  return buffer.toString();
}


/// return hex list like [0x0a, 0x0b]
List<String> genRandomBytesAsHexStr(int len) {
  final data = randomBytesSafe(len);
  return bytesListToHexStrList(data);
}

List<String> bytesListToHexStrList(List<int> bytes) {
  final result = <String>[];

  for(final x in bytes) {
    result.add("0x${_hexChars[x >> 4]}${_hexChars[0xF & x]}");
  }

  return result;
}


Future<String> getJsonStrFromByteStream(Stream<List<int>> byteStream) async {
  return getStrFromByteStream(byteStream);
}

Future<String> getStrFromByteStream(Stream<List<int>> byteStream) async {
  final sb = StringBuffer();

  // or `utf8.decoder.bind(byteStream)`
  await for (final chunk in byteStream.transform(utf8.decoder)) {
    sb.write(chunk);
  }

  return sb.toString();
}

/// safe rename，不会抛异常，如果成功，返回重命名后的文件，否则返回null
Future<File?> safeRename(File file, String newPath, {createParents = true}) async {
  try {
    if(!await file.exists()) {
      return null;
    }

    if(createParents) {
      await File(newPath).parent.create(recursive: true);
    }

    return await file.rename(newPath);
  }catch(e) {
    return null;
  }
}

Future<void> safeDeleteFile(File file) async {
  try {
    await file.delete();
  }catch(_) {
  }
}

Future<void> safeDeleteDir(Directory dir, {recursive = true}) async {
  try {
    await dir.delete(recursive: recursive);
  }catch(_) {
  }
}

// 创建个方法，方便替换实现
DateTime parseDateTime(String formattedTimeStr) {
  // 1. 解析字符串为 DateTime 对象
  // DateTime.parse() 方法能自动识别 ISO 8601 格式，包括末尾的 'Z' (表示 UTC)
  return DateTime.parse(formattedTimeStr);
}

String formatNowTimeWithOffset() {
  return formatTimeWithOffset(DateTime.now());
}

String formatTimeWithOffset(DateTime dt) {
  return formatTime(dt, withMs: true, withOffset: true);
}

String formatTime(DateTime dt, {bool withMs = false, bool withOffset = false}) {
  // 转为本地时间（或保持 dt 已经是本地/所需时区）
  final local = dt.toLocal();

  String two(int n) => n.toString().padLeft(2, '0');
  String three(int n) => n.toString().padLeft(3, '0');

  final y = local.year;
  final m = two(local.month);
  final d = two(local.day);
  final hh = two(local.hour);
  final mm = two(local.minute);
  final ss = two(local.second);

  String ms = '';
  if(withMs) {
    ms = three(local.millisecond);
  }

  String tz = '';
  if(withOffset) {
    // 时区偏移，DateTime.timeZoneOffset 返回 Duration
    final off = local.timeZoneOffset;
    final sign = off.isNegative ? '-' : '+';
    final offAbs = off.abs();
    final offHours = two(offAbs.inHours.remainder(24));
    final offMinutes = two(offAbs.inMinutes.remainder(60));
    tz = 'UTC$sign$offHours${offMinutes == '00' ? '' : ':$offMinutes'}';
  }

  final result = '$y-$m-$d $hh:$mm:$ss';
  if(withMs && withOffset) {
    return '$result.$ms $tz';
  }else if(!withMs && withOffset) {
    return '$result $tz';
  }else if(withMs && !withOffset) {
    return '$result.$ms';
  }else {
    return result;
  }
}

Future<void> doInterruptibleTask<T>({
  required Future<T> task,
  ThrowIfInterrupted? throwIfInterrupted,
  Duration? duration
}) async {
  if(throwIfInterrupted == null) {
    await task;
    return;
  }

  bool done = false;

  // 用 whenComplete，不管是正常完成还是onErr都会执行回调，
  // 只是返回结果不同，如果是正常完成，返回future的结果，若是onErr，
  // 则抛出异常
  task.whenComplete(() => done = true);

  duration = duration ?? const Duration(milliseconds: 1000);
  while(!done) {
    try {
      // 每500毫秒检查一次会话是否已经取消
      await task.timeout(duration);
    } on TimeoutException {
      // 检查任务是否已经取消，若取消则抛异常，结束当前函数
      throwIfInterrupted.call();
    }
  }
}

Future<String> byteStreamToString(Stream<List<int>> byteStream) async {
  final sb = StringBuffer();
  await for(final str in utf8.decoder.bind(byteStream)) {
    sb.write(str);
  }
  return sb.toString();
}

bool isInvalidHostOrPort(String host, int port) {
  return host.isEmpty || isInvalidPort(port);
}

bool isInvalidPort(int? port) {
  return port == null || port < 1;
}

///任一任务完成则立刻添加下一个任务，任一出错则此函数直接抛出异常
///Any task err add next task immediately, any task err throw immediately
Future<void> futureFunctionPool(
  List<Future Function()> futuresFunctions, {
  int max = 5,
  // if got any error:
  // when eagerErr is true, throw as soon as possible;
  // else, throw after all task completed
  // note: set to true cannot promise throw immediately when got an err,
  // maybe will delay, e.g. task3 got err,
  // but error maybe throw after task4 or task5 completed
  bool eagerError = true,
  Future<void> Function()? onFinally,
}) async {
  try {
    await _doFutureFunctionPool(
      futuresFunctions,
      max: max,
      eagerError: eagerError,
    );
  }finally {
    await onFinally?.call();
  }
}

Future<void> _doFutureFunctionPool(
  List<Future Function()> futuresFunctions, {
  int max = 5,
  bool eagerError = true,
}) async {
  // 参数检测需抛异常的一律放最前面
  // 例如这里，这个检测放到列表的空检测前是为了尽早发现参数错误，不然，
  // 如果测试时 futuresFunctions.isEmpty 为 true，而max参数有误，无法立刻发现，
  // 运行时若刚好列表非true，max还是1，就会抛出异常，但这个异常明明可在测试时就抛出的
  if(max < 1) {
    throw AppException("invalid `max` value, expected `max >= 1`, but got: $max");
  }

  if(futuresFunctions.isEmpty) {
    return;
  }

  if(futuresFunctions.length == 1) {
    await futuresFunctions[0]();
    return;
  }

  // x 废弃）最多执行1个任务，一个一个等，其实就是非并发执行
  // 为什么注释：因为还要根据eagerError决定是立刻抛异常，还是全执行完后再抛，
  // 所以不能简单一个一个执行，不如直接走正式流程
  // if(max == 1) {
  //   for(final f in futuresFunctions) {
  //     await f();
  //   }
  //
  //   return;
  // }

  // 并发执行
  int indexOfTask = 0;
  int running = 0;
  int done = 0;
  Object? taskError;
  StackTrace? taskStack;
  final completer = Completer();

  void onValue(int index) {
    done++;
    running--;
  }

  void onError(int index, Object error, StackTrace stack) {
    done++;
    running--;

    // 应该可以保证只设置第一个error吧，因为这些任务运行在同一线程而且是同步调度的，
    // 不过就算无法保证也没事，抛出第2或后续错误也无妨
    if(taskError != null) return;

    taskError = error;
    taskStack = stack;
  }


  while(done != futuresFunctions.length) {
    if(eagerError && taskError != null) {
      break;
    }

    // all tasks launched, no more to run, just wait all done
    if(indexOfTask == futuresFunctions.length) {
      await Future.delayed(const Duration(milliseconds: 20));
      continue;
    }

    // wait a seat for next task
    while(running == max) {
      await Future.delayed(const Duration(milliseconds: 20));
      continue;
    }

    // run task
    running++;
    final currentTaskIndex = indexOfTask++;
    futuresFunctions[currentTaskIndex]().then(
      (v) {
        onValue(currentTaskIndex);
      },
      onError: (error, stack) {
        onError(currentTaskIndex, error, stack);
      }
    );
  }

  if(taskError != null) {
    completer.completeError(taskError!, taskStack);
  }else {
    completer.complete();
  }

  // completer返回的future可通过 await 捕获到异常
  return completer.future;
}

bool isHttpUrl(String str) {
  return str.startsWith("https://") || str.startsWith("http://");
}
