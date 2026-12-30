import 'dart:io';

import 'package:video_player/video_player.dart';

VideoPlayerController createPlatformVideoController(String source) {
  if (source.startsWith('http://') ||
      source.startsWith('https://') ||
      source.startsWith('data:')) {
    return VideoPlayerController.networkUrl(Uri.parse(source));
  }
  return VideoPlayerController.file(File(source));
}
