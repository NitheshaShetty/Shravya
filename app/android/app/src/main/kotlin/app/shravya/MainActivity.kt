package app.shravya

import android.os.StatFs
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity shares the Flutter engine with the media service,
// so reading goes on in the background (ST-15).
class MainActivity : AudioServiceActivity() {
  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    // ST-29: the free space, before a voice pack is downloaded.
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.shravya/storage")
      .setMethodCallHandler { call, result ->
        if (call.method == "freeBytes") {
          result.success(StatFs(filesDir.path).availableBytes)
        } else {
          result.notImplemented()
        }
      }
  }
}
