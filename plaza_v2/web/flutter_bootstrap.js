{{flutter_js}}
{{flutter_build_config}}

// build.sh puts each release in its own folder (/b/<id>/) and fills this in, so
// browsers can keep files for good and never mix two releases. Empty in development.
const release = '';
_flutter.loader.load({
  config: release
    ? { entrypointBaseUrl: release, assetBase: release, canvasKitBaseUrl: release + 'canvaskit/' }
    : {},
});
