# Quran Lab, parked

`QuranLabBridge.kt` is the Android half of تسميع's second engine. It is not
compiled into the app yet. Three things are needed, and the first two are
decisions rather than code:

1. **The SDK** — add `implementation("ai.quranlab:tajweedformer:4.1.0")` to
   `android/app/build.gradle.kts` and move `QuranLabBridge.kt` into
   `android/app/src/main/kotlin/com/quranrooms/app/`.
2. **minSdk 26** — the AAR requires it; the app is on 24. Raising it drops
   Android 7 phones.
3. **The key** — `QURANLAB_KEY=qlk_v1_...` in `android/local.properties`, read
   into `BuildConfig.QURANLAB_KEY` in `build.gradle.kts`. The key belongs to
   `applicationId com.quranrooms.app` and needs the app's signing certificate
   SHA-256 digests registered on its page in the Quran Lab portal before a
   release install is served the model.

The licence is NPL-1.3 (accepted 10 December 2026): free and never sold, the
model is used only through the SDK on the learner's own device, its output is
never used to train another model, and it is never presented as a religious
ruling.

Without the key, `QuranLabEngine.available()` answers false and تسميع runs on
`quran-asr-small` exactly as it does today.
