import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

// Our own YouTube player. YouTube plays only when the page has a real web address
// as its origin, so the page is loaded with our own site as its base.
class YtController {
  final WebViewController web = WebViewController();
  final ValueNotifier<String?> error = ValueNotifier<String?>(null);
  final ValueNotifier<double> pos = ValueNotifier<double>(0);
  final ValueNotifier<double> dur = ValueNotifier<double>(0);
  final ValueNotifier<bool> playing = ValueNotifier<bool>(false);
  final ValueNotifier<double> speed = ValueNotifier<double>(1.0);

  static const _ua =
      'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Mobile Safari/537.36';

  YtController() {
    web
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Color(0xFF000000))
      ..setUserAgent(_ua)
      ..addJavaScriptChannel('Yt', onMessageReceived: (m) {
        final msg = m.message;
        if (msg.startsWith('err:')) {
          error.value = msg.substring(4);
        } else if (msg.startsWith('t:')) {
          final p = msg.substring(2).split(',');
          if (p.length >= 3) {
            pos.value = double.tryParse(p[0]) ?? 0;
            dur.value = double.tryParse(p[1]) ?? 0;
            playing.value = p[2] == '1';
          }
        }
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
    pos.value = 0;
    dur.value = 0;
    playing.value = false;
    web.loadHtmlString(_html.replaceAll('__ID__', id), baseUrl: 'https://dmp.krsnasakti.in/');
  }

  void play() => web.runJavaScript('cmd("play",0)');
  void pause() => web.runJavaScript('cmd("pause",0)');
  void seekBy(int seconds) => web.runJavaScript('cmd("seek",$seconds)');
  void toggle() => playing.value ? pause() : play();
  void seekTo(double seconds) => web.runJavaScript('cmd("seekto",$seconds)');
  void rate(double r) {
    speed.value = r;
    web.runJavaScript('cmd("rate",$r)');
  }

  static const _html = r'''<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{position:absolute;inset:0;width:100%;height:100%}</style></head>
<body><div id="p"></div>
<script src="https://www.youtube.com/iframe_api"></script>
<script>
var player;
function onYouTubeIframeAPIReady(){
  player = new YT.Player('p', {
    width: '100%', height: '100%', videoId: '__ID__',
    playerVars: {playsinline: 1, rel: 0, modestbranding: 1, fs: 0, controls: 0, disablekb: 1, iv_load_policy: 3, autoplay: 1, origin: 'https://dmp.krsnasakti.in'},
    events: {onError: function(e){ Yt.postMessage('err:' + e.data); }}
  });
}
function cmd(c, a){
  if(!player || !player.getCurrentTime) return;
  if(c==='play') player.playVideo();
  else if(c==='pause') player.pauseVideo();
  else if(c==='seek') player.seekTo(player.getCurrentTime()+a, true);
  else if(c==='seekto') player.seekTo(a, true);
  else if(c==='rate') player.setPlaybackRate(a);
}
setInterval(function(){
  if(player && player.getCurrentTime && player.getDuration){
    Yt.postMessage('t:' + player.getCurrentTime() + ',' + player.getDuration() + ',' + (player.getPlayerState()===1 ? 1 : 0));
  }
}, 500);
</script></body></html>''';
}
