# Instagram Reel Counter Changelog

## Implemented

- Replaced scroll-event increments with a screen-qualified counter in the existing `FocusShieldAccessibilityService`. The detector reads only Instagram's active accessibility tree, bounds traversal to 600 nodes and depth 18, and uses Instagram viewer resource-ID patterns or a combined selected-Reels-tab/feed/engagement-controls fallback.
- Counts a visible Reel only after a 1.2-second dwell. Pager indices are used when Instagram supplies them; otherwise vertical scroll deltas are aggregated into one settled transition. Counts and daily/session statistics are persisted locally in Arete SharedPreferences.
- Added native stats bridge and a Digital Wellbeing card for today, session, lifetime, monitoring and permission status.
- Replaced the rotating/random emoji counter pill with a stable brain mark and increasing numeric count.
- Enabled accessibility view-ID reporting and window-content retrieval, with an updated privacy disclosure describing the brief in-memory screen-structure check.
- Preserved the existing Focus Shield implementation and its package blocking flow.
- Fixed an observed movie-theme rendering exception: the radial gradient now has explicit color stops.
- Updated the Android Gradle wrapper, Android Gradle Plugin, and Kotlin plugin to versions accepted by the installed Flutter SDK.

## Validation

- Focused `flutter analyze` on the three Reel-counter Dart files: passed, no issues.
- Earlier full `flutter test`: 6 failures in existing focus/settings/widget tests; they were unrelated to the Reel-counter paths and included missing platform-plugin behavior. No tests were added.
- Release assembly: succeeded with `assembleRelease -x lintVitalAnalyzeRelease`. Flutter's normal release task repeatedly failed because another process held the generated AndroidX JAR used by `lintVitalAnalyzeRelease`; source compilation itself succeeded.
- APK signature: verified; Android debug certificate SHA-256 `f67e9edb740f977d3800296eed04b14ac407e3a53868f85d0c339ba734cb1d20`.
- APK installed as an update and Arete launched on Xiaomi 220333QBI (Android 13 / API 33). No fatal process crash was observed. A rendering exception found on first launch was fixed and removed from the subsequent launch logs.
- The package update reset the master Accessibility switch. After the user re-enabled Areté Focus Shield, Android reported the service bound and receiving the configured events.

## Accuracy and limits

BrainPal's exact Reel classifier, dwell threshold, unique-Reel identity, and duplicate policy were not verified in the available APK investigation. This implementation is an independent accessibility-tree heuristic, not a source-code copy. Instagram can change its view hierarchy, and Android provides no stable API for a Reel's media ID through AccessibilityService. Therefore equivalence, 100% accuracy, precision, recall, and F1 have not been established. They require a controlled manual Reels session with the service enabled; this device run is pending permission reactivation.
- The detector now ignores a transient null `rootInActiveWindow` event instead of ending the Reels state or cancelling an in-progress dwell.
- Final APK path: `build/app/outputs/apk/release/arete ana.apk` (Android 13 device install succeeded; service permission must be re-enabled after the update).

- Regression finding before the final debounce build: after one manual swipe, logs advanced from 140 through 143, with viewer exit/re-entry signals. This was a real duplicate-count failure.
- A later controlled device run exposed another false transition during initial pager setup (`from=0,to=2`), producing a second count without a confirmed user swipe. The tracker was changed so the first pager index establishes the baseline and does not count as a transition. This final change compiled into the APK, but a final device retest is still pending because Wireless ADB disconnected during installation.
- Previous swipe observations are not a final accuracy result: one run advanced 140→143 after one reported swipe, and another reached 182 after a delayed later event. These show the need for the pending final controlled retest; no precision, recall, or F1 is claimed.

## Latest phone verification (2026-11-16)

- Rebuilt and installed `arete ana.apk` on Xiaomi 220333QBI / Android 13 over Wireless ADB. The service remained enabled and bound after this update, with window-content capability and no crashed service.
- Initially, the service was disabled by Android's restricted-settings protection, explaining why the user could not see a counter. After enabling Areté Focus Shield in Settings, Instagram accessibility events arrived.
- Instagram main feed classified as not Reels. Tapping Reels classified as a Reels viewer; after the 1.2-second dwell, the stored/displayed count advanced to 211. A screenshot showed the persistent brain-and-count chip at the top. The chip now remains for the time the Reels viewer is active and is removed on exit.
- During a user-reported single swipe, the count advanced 211→212 after the dwell. Logs then showed further page positions advancing from 2 through 12 and the count reaching 221 while the user was still on Reels. The later transitions are consistent with further pages being viewed, but the exact number of physical swipes was not independently observable. This is not sufficient to calculate precision/recall/F1 or prove duplicate-free counting for every case.
- Android blocked ADB input injection on this Xiaomi, so Home/gesture tests require physical phone interaction. The accessibility service stayed bound and did not crash during the observed run.
- Final installed APK: `build/app/outputs/apk/release/arete ana.apk`; SHA-256 `23D3772BCD9256B934028B3E6D99DB8B6D92D4C78E4FB91E497CB6980D0BED7B`. Focused validation of the final screen path was performed on-device; the full Flutter test suite still has the previously documented unrelated failures.
