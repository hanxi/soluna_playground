package cc.hanxi.playground;

import android.app.NativeActivity;
import android.content.ActivityNotFoundException;
import android.content.Intent;
import android.net.Uri;
import android.widget.Toast;

public final class GameActivity extends NativeActivity {
    public String nativeLibraryDirectory() {
        return getApplicationInfo().nativeLibraryDir;
    }

    public void openUrl(String url) {
        runOnUiThread(() -> {
            try {
                startActivity(new Intent(Intent.ACTION_VIEW, Uri.parse(url)));
            } catch (ActivityNotFoundException error) {
                Toast.makeText(this, "没有可打开此链接的应用", Toast.LENGTH_SHORT).show();
            }
        });
    }
}
