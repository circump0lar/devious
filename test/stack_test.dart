import 'package:devious/src/models.dart';
import 'package:devious/src/stack.dart';
import 'package:flutter_test/flutter_test.dart';

const _parent = Deviation(
  id: 'DEV-1',
  title: 'Pile',
  url: 'https://www.deviantart.com/someone/art/Pile-1',
);

/// La page embarque `additionalMedia` comme une chaîne JSON dans une chaîne
/// JSON : chaque guillemet est précédé d'un antislash.
const _html = r'''
<script>window.__DATA__ = "{\"deviation\":{\"additionalMedia\":[{\"fileId\":11,\"type\":\"png\",\"width\":900,\"height\":1200,\"media\":{\"baseUri\":\"https://img.example/a.png\",\"prettyName\":\"a.png\",\"token\":[\"tok-a\"],\"types\":[{\"t\":\"fullview\",\"c\":\"/v1/fill/w_900,h_1200/<prettyName>-full.jpg\",\"w\":900,\"h\":1200,\"r\":0},{\"t\":\"preview\",\"c\":\"/v1/fill/w_730,h_973/<prettyName>-pre.jpg\",\"w\":730,\"h\":973,\"r\":0}]}},{\"fileId\":12,\"type\":\"mp4\",\"width\":1280,\"height\":720,\"media\":{\"baseUri\":\"https://img.example/b.png\",\"prettyName\":\"b.png\",\"token\":[\"tok-b\"],\"types\":[{\"t\":\"preview\",\"c\":\"/v1/fill/w_730/<prettyName>-pre.jpg\",\"w\":730,\"h\":410,\"r\":0},{\"t\":\"video\",\"b\":\"https://video.example/b-720.mp4\",\"q\":\"720p\",\"d\":42,\"w\":1280,\"h\":720}]}}],\"next\":true}}</script>
''';

void main() {
  test('extrait les fichiers supplémentaires et reconstruit les URLs', () {
    final stack = parseAdditionalMedia(_html, _parent);

    expect(stack, hasLength(2));
    expect(stack.first.id, isNot(_parent.id));
    expect(stack.first.content?.src, contains('/v1/fill/w_900,h_1200/a.png-full.jpg'));
    expect(stack.first.content?.src, contains('token=tok-a'));
    expect(stack.first.thumbs.single.src, isNotEmpty);
  });

  test('reconnaît une vidéo supplémentaire via son URL directe', () {
    final stack = parseAdditionalMedia(_html, _parent);
    final video = stack.last;

    expect(video.isVideo, isTrue);
    expect(video.videos.single.src, 'https://video.example/b-720.mp4');
    expect(video.videos.single.quality, '720p');
    expect(video.videos.single.duration, 42);
    expect(video.videos.single.width, 1280);
  });

  test('ignore une variante volontairement floutée', () {
    const blurred = r'''
{"additionalMedia":[{"fileId":1,"type":"png","width":900,"height":900,"media":{"baseUri":"https://img.example/a.png","prettyName":"a.png","token":["tok"],"types":[{"t":"fullview","c":"/v1/fill/w_900,h_900,blur_103/<prettyName>-full.jpg","r":0},{"t":"preview","c":"/v1/fill/w_730,h_730,blur_47/<prettyName>-pre.jpg","r":0}]}}]}
''';

    expect(parseAdditionalMedia(blurred, _parent), isEmpty);
  });

  test('utilise le jeton file.download quand fullview est brut', () {
    const raw = r'''
{"additionalMedia":[{"fileId":2,"type":"png","width":900,"height":900,"media":{"baseUri":"https://img.example/a.png","prettyName":"a.png","token":["tok-ops","tok-download"],"types":[{"t":"preview","c":"/v1/fill/w_128,h_128/<prettyName>-pre.jpg","r":0},{"t":"fullview","r":1}]}}]}
''';

    final stack = parseAdditionalMedia(raw, _parent);

    expect(stack, hasLength(1));
    expect(stack.single.content?.src, 'https://img.example/a.png?token=tok-download');
  });

  test('renvoie une liste vide sans additionalMedia', () {
    expect(parseAdditionalMedia('<html>rien</html>', _parent), isEmpty);
  });

  test('ignore un JSON tronqué sans lever d’exception', () {
    expect(
      parseAdditionalMedia(r'{"additionalMedia":[{"fileId":1', _parent),
      isEmpty,
    );
  });
}
