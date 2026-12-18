package com.example.baraka30;

import android.app.NotificationManager;
import android.content.Context;
import android.media.*;
import android.net.Uri;
import android.os.*;
import org.json.JSONObject;

final class AzanPlayer {
    private final Context context;
    private final AudioManager audio;
    private final Handler handler=new Handler(Looper.getMainLooper());
    private final AudioAttributes attributes=new AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build();
    private AudioFocusRequest request;
    private MediaPlayer media;
    private AudioManager.OnAudioFocusChangeListener focus;
    private Runnable ended;
    private Runnable failed;

    AzanPlayer(Context c) {
        context=c;
        audio=c.getSystemService(AudioManager.class);
    }

    static boolean audible(Context c) {
        AudioManager manager=c.getSystemService(AudioManager.class);
        return manager.getRingerMode()==AudioManager.RINGER_MODE_NORMAL &&
            manager.getMode()==AudioManager.MODE_NORMAL &&
            manager.getStreamVolume(AudioManager.STREAM_ALARM)>0 &&
            c.getSystemService(NotificationManager.class).getCurrentInterruptionFilter()
                == NotificationManager.INTERRUPTION_FILTER_ALL;
    }
    void start(JSONObject event,Runnable onDone,Runnable onError) {
        ended=onDone;
        failed=onError;
        try {
            if(!audible(context)){finish(false);return;}
            focus=change->{ if(change<0)finish(true); };
            int result;
            if(Build.VERSION.SDK_INT>=26){
                request=new AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attributes).setOnAudioFocusChangeListener(focus).build();
                result=audio.requestAudioFocus(request);
            } else result=audio.requestAudioFocus(focus,AudioManager.STREAM_ALARM,AudioManager.AUDIOFOCUS_GAIN_TRANSIENT);
            if(result!=AudioManager.AUDIOFOCUS_REQUEST_GRANTED){finish(false);return;}
            boolean dawn="fajr".equals(event.optString("key"));
            String voice=event.getString(dawn?"fajr":"voice");
            Uri uri;
            if(voice.startsWith("content://")) uri=Uri.parse(voice);
            else {
                int resource;
                if(dawn && "dawn".equals(voice))resource=R.raw.azan_dawn;
                else if(dawn && "malmo".equals(voice))resource=R.raw.azan_malmo;
                else if(!dawn && "madinah".equals(voice))resource=R.raw.azan_madinah;
                else if(!dawn && "first".equals(voice))resource=R.raw.azan_first;
                else if(!dawn && "second".equals(voice))resource=R.raw.azan_second;
                else throw new IllegalArgumentException();
                // Only allow the five resource names validated above.
                java.io.File downloaded = new java.io.File(context.getFilesDir(),
                    "library/android/app/src/main/res/raw/azan_" + voice + ".mp3");
                uri=downloaded.isFile() ? Uri.fromFile(downloaded)
                    : Uri.parse("android.resource://"+context.getPackageName()+"/"+resource);
            }
            media=new MediaPlayer();
            media.setAudioAttributes(attributes);
            media.setWakeMode(context,PowerManager.PARTIAL_WAKE_LOCK);
            media.setOnCompletionListener(m->finish(true));
            media.setOnErrorListener((m,a,b)->{finish(false);return true;});
            media.setOnPreparedListener(m->{
                if(m!=media)return;
                try {
                    if(m.getDuration()<=0 || m.getDuration()>600000 || !audible(context)){finish(false);return;}
                    handler.removeCallbacksAndMessages(null);
                    float volume=Math.min(100,Math.max(10,event.optInt("volume",70)))/100f;
                    if(event.optBoolean("fade")){
                        m.setVolume(volume*.1f,volume*.1f);
                        for(int i=1;i<=40;i++){
                            final float step=volume*(.1f+.9f*i/40);
                            handler.postDelayed(()->{
                                if(m==media)m.setVolume(step,step);
                            },250L*i);
                        }
                    }else m.setVolume(volume,volume);
                    m.start();
                    handler.postDelayed(()->finish(true),m.getDuration()+3000L);
                } catch(RuntimeException e){finish(false);}
            });
            media.setDataSource(context,uri);
            media.prepareAsync();
            handler.postDelayed(()->finish(false),15000);
        } catch(Exception e){finish(false);}
    }
    private void finish(boolean ok) {
        Runnable callback=ok?ended:failed;
        close();
        if(callback!=null)callback.run();
    }
    void close() {
        ended=null;
        failed=null;
        handler.removeCallbacksAndMessages(null);
        if(media!=null){media.release();media=null;}
        if(Build.VERSION.SDK_INT>=26 && request!=null)audio.abandonAudioFocusRequest(request);
        else if(focus!=null)audio.abandonAudioFocus(focus);
        request=null;
        focus=null;
    }
}
