import 'package:flutter_test/flutter_test.dart';
import 'package:remedia/video.dart';

void main() {
  const post = 'https://www.instagram.com/p/Dbdvl-LPCI2/embed/';
  const clip = 'https://www.tiktok.com/@scout2015/video/6718335390845095173';
  for (final entry in {
    'https://vm.tiktok.com/ZN8VjCdwC/': 'https://vm.tiktok.com/ZN8VjCdwC/',
    'https://instagram.com/reel/Dbdvl-LPCI2/?igsh=abc': post,
    'https://www.instagram.com/nasa/reel/Dbdvl-LPCI2/': post,
    'https://www.instagram.com/reels/Dbdvl-LPCI2/': post,
    'instagr.am/p/Dbdvl-LPCI2/': post,
    'https://www.instagram.com/share/reel/abcdef/?a=1':
        'https://www.instagram.com/share/reel/abcdef/',
    'Look https://www.tiktok.com/@scout2015/video/6718335390845095173?ref=test':
        clip,
    'https://m.tiktok.com/@a.b/video/6718335390845095173/':
        'https://www.tiktok.com/@a.b/video/6718335390845095173',
    'https://vm.tiktok.com/ABCdef/?x=1': 'https://vm.tiktok.com/ABCdef/',
    'https://vt.tiktok.com/ABCdef/': 'https://vt.tiktok.com/ABCdef/',
    'https://www.tiktok.com/t/ABCdef/': 'https://www.tiktok.com/t/ABCdef/',
  }.entries) {
    test(entry.key, () => expect(videoUrl(entry.key), entry.value));
  }
  for (final bad in [
    'https://www.instagram.com/nasa/',
    'https://instagram.com/reel/abc%2Fdef',
    'https://www.tiktok.com/@scout2015',
    'https://tiktok.com.evil.test/@a/video/6718335390845095173',
    'https://vm.tiktok.com/abcde/extra',
    'https://www.instagram.com.evil.test/reel/Dbdvl-LPCI2/',
    'https://www.tiktok.com/@user/video/foo',
  ]) {
    test('Reject $bad', () => expect(videoUrl(bad), isNull));
  }
}
