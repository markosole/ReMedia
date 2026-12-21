import 'package:flutter_test/flutter_test.dart';
import 'package:remedia/video.dart';

void main() {
  const id = 'aqz-KE-bpKQ';
  test('Preserves music tracks and queues', () {
    expect(
      videoUrl('http://music.youtube.com/watch?v=$id&list=PL123&si=ref'),
      'https://music.youtube.com/watch?v=$id&list=PL123',
    );
    expect(
      videoUrl('https://music.youtube.com/playlist?list=PL123'),
      'https://music.youtube.com/playlist?list=PL123',
    );
    expect(videoUrl('https://music.youtube.com/playlist?list=%26host'), isNull);
  });
  test('Opens YouTube home and keeps the Shorts viewer', () {
    expect(videoUrl('youtube.com'), youtubeHome);
    expect(videoUrl('https://www.youtube.com/?feature=test'), youtubeHome);
    expect(
      videoUrl('https://www.youtube.com/shorts/$id?si=ref&t=5'),
      'https://m.youtube.com/shorts/$id?t=5',
    );
    expect(
      videoUrl('https://m.youtube.com/shorts/$id'),
      'https://m.youtube.com/shorts/$id',
    );
    expect(videoUrl('https://www.youtube.com/shorts/no'), isNull);
  });
  const url = 'https://m.youtube.com/watch?v=$id';
  for (final input in [
    'Watch this https://youtu.be/$id?si=abc',
    'youtube.com/live/$id',

    'https://m.youtube.com/embed/$id',
    url,
  ]) {
    test(input, () => expect(videoUrl(input), url));
  }
  test(
    'Keeps playback position',
    () => expect(videoUrl('https://youtu.be/$id?t=1m4s'), '$url&t=1m4s'),
  );
  for (final input in [
    '',
    'https://youtu.be/123',
    'https://youtube.com.example.org/watch?v=$id',
    'https://youtube.com@evil.org/watch?v=$id',
    'javascript:alert(1)',
    'https://youtu.be/%FF',
    'https://youtube.com/watch?v=%FF',
    'https://youtube.com/playlist?list=$id',
  ]) {
    test('Reject $input', () => expect(videoUrl(input), isNull));
  }
}
