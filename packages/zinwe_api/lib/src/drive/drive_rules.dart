import '../models/chat_file.dart';

/// Where a new file from this phone goes (v18 §3.5 `decide()`, a copy of
/// `z_drive.rules.decide_with` for the sheet; the server's answer wins).
///
/// A phone never keeps a file (`can_hold` false), so the answer is either
/// [drive] or refused with a [reason] and the server's words for it.
final class DriveDecision {
  const DriveDecision.drive() : refused = false, reason = '', detail = '';
  const DriveDecision.refused(this.reason, this.detail) : refused = true;

  final bool refused;

  /// `no_drive`, `rule_pc`, `direct_chat` or `private_task` (v18 §3.6).
  final String reason;

  /// The plain sentence the server answers for [reason].
  final String detail;
}

const int _mb = 1048576;

const Set<String> _imageExts = {
  'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif', 'avif', //
  'tif', 'tiff',
};
const Set<String> _videoExts = {
  'mp4',
  'm4v',
  'mov',
  'avi',
  'mkv',
  'webm',
  'wmv',
  '3gp',
  'mpg',
  'mpeg',
};
const Set<String> _audioExts = {
  'mp3',
  'wav',
  'm4a',
  'aac',
  'ogg',
  'oga',
  'opus',
  'flac',
  'wma',
};
const Set<String> _documentExts = {
  'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt', 'csv', 'rtf', //
  'odt', 'ods', 'odp', 'md',
};

/// Names that can run code on a PC (`z_chat.files.RISKY_EXTS`): always kind
/// `file`, never on a task, opened with care.
const Set<String> riskyExtensions = {
  'exe', 'msi', 'bat', 'cmd', 'com', 'scr', 'ps1', 'vbs', 'vbe', 'js', //
  'jse', 'wsf', 'hta', 'lnk', 'reg', 'jar', 'appx', 'msix',
};

/// Kinds a task takes (`z_devices.task_service.FILE_KINDS`; L38: no video
/// on tasks, and no sound files: voice notes are chat).
const Set<String> taskFileKinds = {'image', 'document', 'file'};

/// The server's words when a task refuses a file's type
/// (`task_service.FILE_TYPE_REFUSED`).
const String taskFileRefused = "This type of file can't go on a task.";

/// True when a task takes a file with this [name] and [mime]: not a risky
/// name, and a kind in [taskFileKinds].
bool taskTakesFile(String name, [String mime = '']) =>
    !isRiskyName(name) && taskFileKinds.contains(fileKindOf(name, mime));

String _ext(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
}

/// `image`, `video`, `audio`, `document` or `file`, as the server reads a
/// name and type (`z_chat.files.kind_for`).
String fileKindOf(String name, [String mime = '']) {
  final ext = _ext(name);
  if (riskyExtensions.contains(ext)) return 'file';
  final base = mime.split(';').first.trim().toLowerCase();
  if ({'webm', 'mp4', 'ogg'}.contains(ext) &&
      {'audio/webm', 'audio/ogg', 'audio/mp4'}.contains(base)) {
    return 'audio';
  }
  if (_imageExts.contains(ext)) return 'image';
  if (_videoExts.contains(ext)) return 'video';
  if (_audioExts.contains(ext)) return 'audio';
  if (_documentExts.contains(ext)) return 'document';
  if (ext == 'svg' || ext == 'svgz' || base.contains('svg')) return 'file';
  if (base.startsWith('image/')) return 'image';
  if (base.startsWith('video/')) return 'video';
  if (base.startsWith('audio/')) return 'audio';
  return 'file';
}

/// True when [name] can run code on a PC.
bool isRiskyName(String name) => riskyExtensions.contains(_ext(name));

const Map<String, String> _kindWords = {
  'image': 'Pictures',
  'video': 'Videos',
  'audio': 'Sound files',
  'document': 'Documents',
  'file': 'Files',
};

/// The server's words for a refusal (`z_drive.rules.REASON_TEXT`).
String refusalText(String reason, {String kind = 'file', num? overMb}) =>
    switch (reason) {
      'rule_pc' =>
        overMb == null
            ? '${_kindWords[kind] ?? 'Files'} are sent from a PC.'
            : '${_kindWords[kind] ?? 'Files'} over ${overMb.toInt()} MB are '
                  'sent from a PC.',
      'direct_chat' =>
        'Files in a direct chat are sent from the Zinwe app on your PC.',
      'private_task' => 'Files on a private task stay on your PC.',
      'private_note' => 'Files on a private note stay on your PC.',
      _ => 'Add files from the Zinwe app on your PC.',
    };

/// [decideStore] for a phone (can't hold): DR7 first (a direct chat, a
/// private task, a new personal task never go to Drive), then the first
/// matching rule, else the mode; `ask` becomes `drive`, `pc` is refused.
///
/// [privateTask]: the task is a `private` personal task.
DriveDecision decideStore({
  required DriveRules? rules,
  required String kind,
  required int size,
  required FileTarget target,
  bool privateTask = false,
}) {
  if (rules == null || !rules.connected) {
    return DriveDecision.refused('no_drive', refusalText('no_drive'));
  }
  if (target.kind == 'direct') {
    return DriveDecision.refused('direct_chat', refusalText('direct_chat'));
  }
  if ((target.kind == 'task' && privateTask) ||
      (target.kind == 'new_task' && (target.personal ?? false))) {
    return DriveDecision.refused('private_task', refusalText('private_task'));
  }
  DriveRule? row;
  for (final r in rules.rules) {
    if (r.kinds.isNotEmpty && !r.kinds.contains(kind)) continue;
    final over = r.overMb;
    if (over != null && !(size > over * _mb)) continue;
    row = r;
    break;
  }
  final store = row?.then ?? rules.mode;
  if (store == 'pc') {
    final over = row?.overMb;
    return DriveDecision.refused(
      'rule_pc',
      refusalText('rule_pc', kind: kind, overMb: over),
    );
  }
  return const DriveDecision.drive();
}
