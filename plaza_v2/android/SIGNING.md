# The Plaza signing key

Android only installs an update if it is signed with the same key as the app already on the phone. **If this key is lost, every user must delete Plaza and install it again.** So it is made once, kept in two safe places, and never committed.

## 1. Make the key (once, on your own computer or the server)

```sh
keytool -genkeypair -keystore plaza.jks -storetype PKCS12 -alias plaza \
  -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=Plaza"
```

It asks for a password. Choose a long one and keep it in a password manager. Copy `plaza.jks` to a second place that isn't the server.

## 2. Give it to the build

GitHub → the repository → Settings → Secrets and variables → Actions:

| Secret | What to put |
|---|---|
| `PLAZA_KEYSTORE_BASE64` | the output of `base64 -w0 plaza.jks` |
| `PLAZA_KEYSTORE_PASSWORD` | the password |
| `SUPABASE_ANON_KEY` | the public (anon) key |
| `MAPBOX_TOKEN` | a public `pk.` token **without URL restrictions** (the website's token only works on the website). Without it the maps stay empty |

Then Actions → "Build Plaza Android app" → Run workflow. The app is attached to the run. Nothing is published.

To build on your own computer, put this in `android/key.properties` (ignored by git):

```
storeFile=/full/path/plaza.jks
storePassword=...
```

Without a key the build makes **Plaza test**, a separate app that can sit next to the real one.

## 3. Let shared links open in the app

```sh
keytool -list -v -keystore plaza.jks -alias plaza | grep SHA256
```

It isn't secret. The current one is already in `build.sh` and `plaza_share/app/.well-known/assetlinks.json/route.ts`; the setting `ANDROID_CERT_SHA256` overrides it.

To sign a finished APK by hand: `apksigner sign --ks plaza.jks --ks-key-alias plaza --ks-pass file:password app.apk`. Leave out `--key-pass`: with the same file for both, apksigner reads a second line and fails.

## 4. Send out an update

1. Raise both numbers in `pubspec.yaml`, for example `2.0.1+21`. Phones compare the number after the `+` (under 1000).
2. Build and sign with the same key. Name the files `plaza-2.0.1.apk` and `plaza-2.0.1-32bit.apk`.
3. Upload both to the public `apps` storage folder. Use new names each time: Cloudflare keeps old files for hours.
4. `python3 plaza_v2/tool/release_app.py <folder> "What is new"`, then merge into `main`.

Within minutes, every older Plaza shows "Update Plaza" when it opens and can't be used until it is updated. Without a connection it opens as usual. To undo a bad release, revert that merge; phones that already updated need a newer build.
