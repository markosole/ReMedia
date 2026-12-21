const youtubeHome = 'https://m.youtube.com/';

/// Only forward video identifiers and playback position to the web player.
String? videoUrl(String text) {
  try {
    return _parse(text);
  } on FormatException {
    return null;
  }
}

String? _parse(String text) {
  final link =
      RegExp(
        r'https?://[^\s<>"]+',
        caseSensitive: false,
      ).firstMatch(text)?.group(0) ??
      text.trim();
  final uri = Uri.tryParse(link.contains('://') ? link : 'https://$link');
  if (uri == null ||
      !{'https', 'http'}.contains(uri.scheme) ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort) {
    return null;
  }
  final parts = uri.pathSegments;
  if (const {
    'www.instagram.com',
    'instagram.com',
    'm.instagram.com',
    'instagr.am',
  }.contains(uri.host)) {
    final path = parts.where((part) => part.isNotEmpty).toList();
    if (path.length == 3 &&
        path.first == 'share' &&
        {'reel', 'p'}.contains(path[1]) &&
        _code.hasMatch(path.last)) {
      return Uri.https('www.instagram.com', '/${path.join('/')}/').toString();
    }
    if (path.length == 3 &&
        RegExp(r'^[A-Za-z0-9._]{1,30}$').hasMatch(path.first)) {
      path.removeAt(0);
    }
    if (path.length != 2 ||
        !{'reel', 'reels', 'p', 'tv'}.contains(path.first) ||
        !_code.hasMatch(path.last)) {
      return null;
    }
    return 'https://www.instagram.com/p/${path.last}/embed/';
  }
  if (const {'vm.tiktok.com', 'vt.tiktok.com'}.contains(uri.host)) {
    if (parts.isEmpty ||
        !_code.hasMatch(parts.first) ||
        parts.skip(1).any((s) => s.isNotEmpty)) {
      return null;
    }
    return 'https://${uri.host}/${parts.first}/';
  }
  if (const {
    'www.tiktok.com',
    'm.tiktok.com',
    'tiktok.com',
  }.contains(uri.host)) {
    final path = parts.where((part) => part.isNotEmpty).toList();
    if (path.length == 2 && path.first == 't' && _code.hasMatch(path.last)) {
      return 'https://www.tiktok.com/t/${path.last}/';
    }
    if (path.length != 3 ||
        !RegExp(r'^@[a-zA-Z0-9._]{1,30}$').hasMatch(path.first) ||
        path[1] != 'video' ||
        !RegExp(r'^[0-9]{15,22}$').hasMatch(path.last)) {
      return null;
    }
    return 'https://www.tiktok.com/${path.join('/')}';
  }
  final music = uri.host == 'music.youtube.com';
  final list = uri.queryParameters['list'];
  final validList =
      list != null && RegExp(r'^[A-Za-z0-9_-]{2,150}$').hasMatch(list);
  if (music && uri.path == '/playlist' && validList) {
    return Uri.https(uri.host, '/playlist', {'list': list}).toString();
  }
  String? id;
  if (uri.host == 'youtu.be' && parts.isNotEmpty) {
    id = parts.first;
  } else if ({
    'www.youtube.com',
    'youtube.com',
    'music.youtube.com',
    'm.youtube.com',
  }.contains(uri.host)) {
    if (!music && (uri.path.isEmpty || uri.path == '/')) return youtubeHome;
    if (uri.path == '/watch') {
      id = uri.queryParameters['v'];
    } else if (parts.length >= 2 &&
        {'shorts', 'live', 'embed'}.contains(parts.first)) {
      id = parts[1];
    }
  }
  if (id == null || !RegExp(r'^[a-zA-Z0-9_-]{11}$').hasMatch(id)) return null;
  final time =
      uri.queryParameters['t'] ??
      uri.queryParameters['start'] ??
      uri.fragment.replaceFirst('t=', '');
  final hasTime =
      time.isNotEmpty && RegExp(r'^(\d+h)?(\d+m)?(\d+s?)?$').hasMatch(time);
  if (!music && uri.host != 'youtu.be' && parts.first == 'shorts') {
    return Uri.https(
      'm.youtube.com',
      '/shorts/$id',
      hasTime ? {'t': time} : null,
    ).toString();
  }
  return Uri.https(music ? uri.host : 'm.youtube.com', '/watch', {
    'v': id,
    if (music && validList) 'list': list,
    if (hasTime) 't': time,
  }).toString();
}

final _code = RegExp(r'^[A-Za-z0-9_-]{5,64}$');
