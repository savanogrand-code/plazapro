import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:http/http.dart';
import 'package:http/io_client.dart';

/// One client for posts and photos. Opening a connection takes three trips to the server before anything is asked,
/// and on a phone that is often most of the wait, so connections stay open while someone reads a post.
Client openConnections() {
  final client = IOClient(HttpClient()
    ..idleTimeout = const Duration(seconds: 90)
    ..connectionTimeout = const Duration(seconds: 15));
  // Same folder as before, so photos already on the phone stay. A photo is about 30 KB
  CachedNetworkImageProvider.defaultCacheManager =
      CacheManager(Config('libCachedImageData', maxNrOfCacheObjects: 1000, fileService: HttpFileService(httpClient: client)));
  return client;
}
