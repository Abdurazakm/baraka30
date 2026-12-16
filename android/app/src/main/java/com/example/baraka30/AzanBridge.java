package com.example.baraka30;

import android.app.*;
import android.content.*;
import android.media.*;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import io.flutter.plugin.common.BinaryMessenger;
import io.flutter.plugin.common.MethodChannel;
import org.json.JSONObject;
import java.util.HashMap;
import java.util.Map;

public final class AzanBridge {
    private static final int PICK = 7463;
    private final Activity activity;
    private final MethodChannel channel;
    private final MethodChannel widget;
    private final JournalAuth auth=new JournalAuth();
    private MethodChannel.Result pending;

    public AzanBridge(Activity activity, BinaryMessenger messenger) {
        this.activity = activity;
        widget=new MethodChannel(messenger,"baraka30/widget");
        widget.setMethodCallHandler((call,reply)->{
            if("launch".equals(call.method))reply.success(tab(activity.getIntent()));
            else if("plan".equals(call.method)){
                PrayerWidget.save(activity,new JSONObject((Map<?,?>)call.arguments));
                reply.success(null);
            }else reply.notImplemented();
        });
        channel = new MethodChannel(messenger, "baraka30/azan");
        channel.setMethodCallHandler((call, reply) -> {
            try {
                switch (call.method) {
                    case "authenticate":
                        auth.show(activity,(String)call.arguments,reply);
                        break;
                    case "secureJournal":
                        int flag=android.view.WindowManager.LayoutParams.FLAG_SECURE;
                        if(Boolean.TRUE.equals(call.arguments))activity.getWindow().addFlags(flag);
                        else activity.getWindow().clearFlags(flag);
                        reply.success(null);
                        break;
                    case "health":
                        reply.success(AlarmHealth.inspect(activity));
                        break;
                    case "test":
                        AlarmHealth.schedule(activity,new JSONObject((Map<?,?>)call.arguments));
                        reply.success(null);
                        break;
                    case "cancelTest":
                        AlarmHealth.cancel(activity);
                        reply.success(null);
                        break;
                    case "quiet":
                        AlarmHealth.quiet(activity,(int)call.arguments);
                        reply.success(null);
                        break;
                    case "appSettings":
                    case "soundSettings":
                        activity.startActivity(call.method.equals("soundSettings")
                            ? new Intent(Settings.ACTION_SOUND_SETTINGS)
                            : new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,Uri.parse("package:"+activity.getPackageName())));
                        reply.success(null);
                        break;
                    case "status":
                        Map<String,Boolean> status = new HashMap<>();
                        status.put("exact", AzanReceiver.exact(activity));
                        status.put("screen", AzanReceiver.fullScreen(activity));
                        status.put("notify", AzanReceiver.notifications(activity));
                        status.put("sound", AzanPlayer.audible(activity));
                        reply.success(status);
                        break;
                    case "exact":
                    case "screen":
                    case "notifications":
                        String action = call.method.equals("exact") ? Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM :
                            call.method.equals("screen") ? Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT :
                            Settings.ACTION_APP_NOTIFICATION_SETTINGS;
                        Intent settings = new Intent(action);
                        if (call.method.equals("notifications")) {
                            settings.putExtra(Settings.EXTRA_APP_PACKAGE,activity.getPackageName());
                        } else settings.setData(Uri.parse("package:"+activity.getPackageName()));
                        try { activity.startActivity(settings); }
                        catch (ActivityNotFoundException missing) {
                            activity.startActivity(new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:"+activity.getPackageName())));
                        }
                        reply.success(null);
                        break;
                    case "schedule":
                        AzanReceiver.replace(activity, new JSONObject((Map<?,?>) call.arguments));
                        reply.success(null);
                        break;
                    case "preview":
                        JSONObject args = new JSONObject((Map<?,?>) call.arguments);
                        boolean dawn = args.optBoolean("dawn");
                        args.put("key", dawn ? "fajr" : "dhuhr");
                        args.put("name", dawn ? (PrayerWidget.label(activity, "Fajr", args.optBoolean("am") ? "ፈጅር" : "Fajr")) :
                            (PrayerWidget.label(activity, "Dhuhr", args.optBoolean("am") ? "ዙህር" : "Dhuhr")));
                        activity.startActivity(AzanActivity.intent(activity,args,true));
                        reply.success(null);
                        break;
                    case "choose":
                        if (pending != null) throw new IllegalStateException();
                        Intent pick = new Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE).setType("audio/*")
                            .putExtra(Intent.EXTRA_LOCAL_ONLY,true)
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION|Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION);
                        activity.startActivityForResult(pick,PICK);
                        pending = reply;
                        break;
                    default: reply.notImplemented();
                }
            } catch (Exception error) { reply.error(call.method,"Azan setting unavailable",null); }
        });
    }

    public boolean result(int code,int outcome,Intent data) {
        if (code != PICK) return false;
        MethodChannel.Result reply = pending;
        pending = null;
        if (reply == null) return true;
        Uri uri = data == null ? null : data.getData();
        if (outcome != Activity.RESULT_OK || uri == null) { reply.success(null); return true; }
        try {
            if (!"content".equals(uri.getScheme())) throw new IllegalArgumentException();
            ContentResolver resolver = activity.getContentResolver();
            String mime = resolver.getType(uri);
            if (mime == null || !mime.startsWith("audio/")) throw new IllegalArgumentException();
            resolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION);
            reply.success(uri.toString());
        } catch (Exception e) { reply.error("file","Choose a local audio file",null); }
        return true;
    }

    private int tab(Intent intent){
        if(intent==null)return 0;
        int t=intent.getIntExtra("tab",0);
        if(!((t>=1 && t<=3) || t==28 || t==133 || t==134) || !("com.example.baraka30.TAB."+t).equals(intent.getAction()))return 0;
        intent.removeExtra("tab");
        return t;
    }
    public void open(Intent intent){
        int index=tab(intent);
        if(index>0)widget.invokeMethod("open",index);
    }
    public void close() {
        widget.setMethodCallHandler(null);
        auth.cancel();
        channel.setMethodCallHandler(null);
        if (pending != null) pending.success(null);
        pending = null;
    }
}
