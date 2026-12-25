package com.marc.huchaloca;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.DialogInterface;
import android.content.SharedPreferences;
import android.os.Bundle;
import android.view.View;
import android.webkit.*;
import android.widget.Toast;
import java.io.*;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import org.json.JSONObject;

/** Muestra el juego y, al abrirse, mira si hay una version nueva publicada. */
public class Principal extends Activity {
    static final String ORIGEN = "https://hucha.local/";
    static final String REPO = "https://raw.githubusercontent.com/MarcUrquizu/hucha-loca/main/juego/";
    WebView web;
    SharedPreferences pref;
    volatile boolean ocupado;
    boolean dijoNo;
    long ultima = -1;

    @Override protected void onCreate(Bundle b) {
        super.onCreate(b);
        pref = getSharedPreferences("app", 0);
        // si el APK trae una version igual o mas nueva que la descargada, manda la del APK
        if (incluida() >= pref.getInt("version", 0)) { descargado().delete(); pref.edit().remove("version").apply(); }
        web = new WebView(this);
        web.setBackgroundColor(0xff0a0e26);
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setMediaPlaybackRequiresUserGesture(false);
        s.setTextZoom(100);
        s.setAllowFileAccess(false);
        web.setWebViewClient(new WebViewClient() {
            @Override public WebResourceResponse shouldInterceptRequest(WebView v, WebResourceRequest r) {
                if (!r.getUrl().toString().startsWith(ORIGEN)) return null;
                String p = r.getUrl().getPath();
                try {
                    if ("/".equals(p)) return new WebResourceResponse("text/html", "utf-8", juego());
                } catch (IOException e) { /* cae al vacio */ }
                return new WebResourceResponse("text/plain", "utf-8", new ByteArrayInputStream(new byte[0]));
            }
            public boolean shouldOverrideUrlLoading(WebView v, WebResourceRequest r) {
                return !r.getUrl().toString().startsWith(ORIGEN);
            }
        });
        setContentView(web);
        web.loadUrl(ORIGEN);
    }

    File descargado() { return new File(getFilesDir(), "juego.html"); }

    InputStream juego() throws IOException {
        File f = descargado();
        return pref.getInt("version", 0) > 0 && f.exists() ? new FileInputStream(f) : getAssets().open("index.html");
    }

    int incluida() {
        try { return new JSONObject(new String(leer(getAssets().open("version.json")), "UTF-8")).getInt("version"); }
        catch (Exception e) { return 1; }
    }

    int actual() { return Math.max(incluida(), descargado().exists() ? pref.getInt("version", 0) : 0); }

    static byte[] leer(InputStream in) throws IOException {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        byte[] t = new byte[16384];
        try { for (int n; (n = in.read(t)) > 0; ) o.write(t, 0, n); } finally { in.close(); }
        return o.toByteArray();
    }

    static byte[] bajar(String archivo) throws IOException {
        HttpURLConnection c = (HttpURLConnection) new URL(REPO + archivo + "?t=" + System.currentTimeMillis()).openConnection();
        c.setConnectTimeout(8000);
        c.setReadTimeout(20000);
        c.setUseCaches(false);
        try {
            if (c.getResponseCode() != 200) throw new IOException("HTTP " + c.getResponseCode());
            return leer(c.getInputStream());
        } finally { c.disconnect(); }
    }

    void buscar() {
        if (ocupado || dijoNo) return;
        ocupado = true;
        new Thread() { @Override public void run() {
            try {
                final JSONObject v = new JSONObject(new String(bajar("version.json"), "UTF-8"));
                if (v.getInt("version") > actual()) {
                    runOnUiThread(new Runnable() { public void run() { preguntar(v); } });
                    return;
                }
            } catch (Exception e) { /* sin internet o sin publicar: se juega igual */ }
            ocupado = false;
        } }.start();
    }

    void preguntar(final JSONObject v) {
        if (isFinishing() || isDestroyed()) { ocupado = false; return; }
        new AlertDialog.Builder(this)
            .setTitle("Hay una nueva actualización")
            .setMessage("Versión " + v.optInt("version") + "\n\n" + v.optString("notas"))
            .setCancelable(false)
            .setPositiveButton("Actualizar", new DialogInterface.OnClickListener() {
                public void onClick(DialogInterface d, int w) { actualizar(v); } })
            .setNegativeButton("No actualizar", new DialogInterface.OnClickListener() {
                public void onClick(DialogInterface d, int w) { dijoNo = true; ocupado = false; } })
            .show();
    }

    void actualizar(final JSONObject v) {
        aviso("Actualizando…");
        new Thread() { @Override public void run() {
            try {
                byte[] html = bajar("index.html");
                StringBuilder h = new StringBuilder();
                for (byte x : MessageDigest.getInstance("SHA-256").digest(html)) h.append(String.format("%02x", x));
                if (!h.toString().equalsIgnoreCase(v.getString("sha256"))) throw new IOException("huella distinta");
                File t = new File(getFilesDir(), "juego.tmp");
                FileOutputStream o = new FileOutputStream(t);
                try { o.write(html); o.getFD().sync(); } finally { o.close(); }
                if (!t.renameTo(descargado())) throw new IOException("no se pudo guardar");
                pref.edit().putInt("version", v.getInt("version")).commit();
                runOnUiThread(new Runnable() { public void run() { web.reload(); aviso("Juego actualizado"); } });
            } catch (Exception e) {
                runOnUiThread(new Runnable() { public void run() { aviso("No se ha podido actualizar. Prueba en unos minutos."); } });
            }
            ocupado = false;
        } }.start();
    }

    void aviso(String s) { Toast.makeText(this, s, Toast.LENGTH_LONG).show(); }

    @Override protected void onResume() {
        super.onResume();
        web.onResume();
        long a = android.os.SystemClock.elapsedRealtime();
        if (ultima < 0 || a - ultima > 600000) { ultima = a; buscar(); }
    }
    @Override protected void onPause() { web.onPause(); super.onPause(); }
    @Override protected void onDestroy() { web.destroy(); super.onDestroy(); }
    @Override public void onBackPressed() { moveTaskToBack(true); }
    @Override public void onWindowFocusChanged(boolean f) {
        super.onWindowFocusChanged(f);
        if (f) web.setSystemUiVisibility(View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY | View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_LAYOUT_STABLE);
    }
}
