package ba.reflect.remedia.filtercheck;

import android.app.Instrumentation;
import android.os.Bundle;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import java.io.InputStream;
import java.util.Scanner;

public class Check extends Instrumentation {
    private String asset(String file) throws Exception {
        try (InputStream input = getContext().getAssets().open(file);
                Scanner scanner = new Scanner(input,"UTF-8")) {
            return scanner.useDelimiter("\\A").next();
        }
    }

    @Override public void onCreate(Bundle args) {
        try {
            WebView web = new WebView(getTargetContext());
            web.getSettings().setJavaScriptEnabled(true);
            web.setWebViewClient(new WebViewClient() {
                @Override public void onPageFinished(WebView view, String url) {
                    view.evaluateJavascript("window.result", value -> {
                        Bundle result = new Bundle();
                        result.putString("filter", value);
                        view.destroy();
                        finish(value.contains("PASS") ? -1 : 0, result);
                    });
                }
            });
            String html = "<!doctype html><script>" + asset("player.js").replace("DEFAULT_MUTED","true")
                + "</script><body><video></video><script>" + asset("fixture.js") + "</script></body>";
            web.loadDataWithBaseURL("https://example.invalid/", html, "text/html", "UTF-8", null);
        } catch (Exception e) {
            Bundle result = new Bundle();
            result.putString("error", e.toString());
            finish(0, result);
        }
    }
}
