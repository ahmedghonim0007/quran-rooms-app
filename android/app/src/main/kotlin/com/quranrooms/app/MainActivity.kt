package com.quranrooms.app

import com.ryanheise.audioservice.AudioServiceActivity

/// AudioServiceActivity so playback keeps running with a media notification
/// when the app is in the background.
class MainActivity : AudioServiceActivity()
