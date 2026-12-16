package com.example.baraka30;

import android.app.*;
import android.os.*;
import android.hardware.biometrics.*;
import io.flutter.plugin.common.MethodChannel;

// Device authentication protects the UI. The journal is still stored locally.
final class JournalAuth {
    private CancellationSignal signal;
    private MethodChannel.Result waiting;
    void show(Activity a,String title,MethodChannel.Result reply){
        if(Build.VERSION.SDK_INT<29 || waiting!=null ||
            !a.getSystemService(KeyguardManager.class).isDeviceSecure()){
            reply.success(false);return;
        }
        waiting=reply;
        try{
            BiometricPrompt.Builder prompt=new BiometricPrompt.Builder(a).setTitle(title);
            if(Build.VERSION.SDK_INT>=30) prompt.setAllowedAuthenticators(
                BiometricManager.Authenticators.BIOMETRIC_STRONG | BiometricManager.Authenticators.DEVICE_CREDENTIAL);
            else prompt.setDeviceCredentialAllowed(true);
            signal=new CancellationSignal();
            prompt.build().authenticate(signal,a.getMainExecutor(),new BiometricPrompt.AuthenticationCallback(){
                @Override public void onAuthenticationError(int code,CharSequence why){finish(reply,false);}
                @Override public void onAuthenticationSucceeded(BiometricPrompt.AuthenticationResult result){finish(reply,true);}
            });
        }catch(RuntimeException e){finish(reply,false);}
    }
    private void finish(MethodChannel.Result reply,boolean success){
        if(waiting!=reply)return;
        waiting=null;
        signal=null;
        reply.success(success);
    }
    void cancel(){
        if(signal!=null)signal.cancel();
        if(waiting!=null)finish(waiting,false);
    }
}
