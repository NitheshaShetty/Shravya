package app.shravya

import com.ryanheise.audioservice.AudioServiceActivity

// AudioServiceActivity shares the Flutter engine with the media service,
// so reading goes on in the background (ST-15).
class MainActivity : AudioServiceActivity()
