import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

// Our own YouTube player. YouTube plays only when the page has a real web address
// as its origin, so the page is loaded with our own site as its base.
class YtController {
  final WebViewController web = WebViewController();
  final ValueNotifier<String?> error = ValueNotifier<String?>(null);

  static const _ua =
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  YtController() {
    web
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF000000))
      ..setUserAgent(_ua)
      ..addJavaScriptChannel('Yt', onMessageReceived: (m) {
        error.value = m.message.startsWith('err:') ? m.message.substring(4) : null;
      });
    final p = web.platform;
    if (p is AndroidWebViewController) {
      p.setMediaPlaybackRequiresUserGesture(false);
    }
  }

  // Pulls the video id out of any usual YouTube link.
  static String? idFrom(String url) {
    final u = Uri.tryParse(url.trim());
    if (u == null) return null;
    String? id;
    if (u.host.contains('youtu.be')) {
      id = u.pathSegments.isNotEmpty ? u.pathSegments.first : null;
    } else if (u.queryParameters['v'] != null) {
      id = u.queryParameters['v'];
    } else if (u.pathSegments.length >= 2 && const ['live', 'embed', 'shorts', 'v'].contains(u.pathSegments.first)) {
      id = u.pathSegments[1];
    }
    if (id != null && RegExp(r'^[A-Za-z0-9_-]{6,20}$').hasMatch(id)) return id;
    return null;
  }

  void load(String id) {
    error.value = null;
    web.loadHtmlString(_html.replaceAll('__ID__', id), baseUrl: 'https://dmp.krsnasakti.in/');
  }

  void play() => web.runJavaScript('cmd("play",0)');
  void pause() => web.runJavaScript('cmd("pause",0)');
  void seekBy(int seconds) => web.runJavaScript('cmd("seek",$seconds)');
  void rate(double r) => web.runJavaScript('cmd("rate",$r)');

  static const _html = r'''<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{position:absolute;inset:0;width:100%;height:100%}</style></head>
<body><div id="p"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player;
function onYouTubeIframeAPIReady(){
  player = new YT.Player('p', {
    width: '100%', height: '100%', videoId: '__ID__',
    playerVars: {playsinline: 1, rel: 0, modestbranding: 1, fs: 0, autoplay: 1, origin: 'https://dmp.krsnasakti.in'},
    events: {onError: function(e){ Yt.postMessage('err:' + e.data); }}
  });
}
function cmd(c, a){
  if(!player || !player.getCurrentTime) return;
  if(c==='play') player.playVideo();
  else if(c==='pause') player.pauseVideo();
  else if(c==='seek') player.seekTo(player.getCurrentTime()+a, true);
  else if(c==='rate') player.setPlaybackRate(a);
}
</script></body></html>''';
}
