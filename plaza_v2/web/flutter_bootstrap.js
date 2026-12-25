{{flutter_js}}
{{flutter_build_config}}

// scripts/pack_web.mjs puts these in folders of their own under /b/ and fills in the names, so browsers can keep the
// files for good and never mix two releases. Empty in development.
const code = '', engine = '', assets = '';
const open = from => _flutter.loader.load({
  config: from ? { entrypointBaseUrl: from + code, assetBase: from + assets, canvasKitBaseUrl: from + engine + 'canvaskit/' } : {},
});
// The smaller copies, if the host labels them the way this browser needs
if (code) fetch('/b/z/ok.json').then(r => r.json()).then(() => open('/b/z/'), () => open('/b/'));
else open('');
