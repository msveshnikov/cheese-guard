package com.maxsoft.ballsads;

import android.app.Activity;
import android.os.SystemClock;
import android.util.Log;

import androidx.annotation.NonNull;

import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import com.google.android.ump.ConsentInformation;
import com.google.android.ump.ConsentRequestParameters;
import com.google.android.ump.UserMessagingPlatform;

import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.HashSet;
import java.util.Set;

/**
 * Rewarded AdMob ads with Google UMP consent. GDScript: Engine.get_singleton("BallsAds").
 * No ad is requested before UMP says it is allowed (canRequestAds).
 */
public class BallsAds extends GodotPlugin {
    private static final String TAG = "BallsAds";
    private static final long AD_LIFETIME_MS = 55 * 60 * 1000L;   // a loaded rewarded ad expires after an hour

    private volatile RewardedAd ad;
    private volatile long loadedAt = 0;
    private volatile String unit = "";
    private volatile boolean privacyRequired = false;
    // UI thread only:
    private boolean loading = false;
    private boolean started = false;
    private boolean sdkStarted = false;
    private boolean sdkReady = false;
    private boolean earned = false;

    public BallsAds(Godot godot) { super(godot); }

    @NonNull @Override public String getPluginName() { return "BallsAds"; }

    @NonNull @Override public Set<SignalInfo> getPluginSignals() {
        Set<SignalInfo> s = new HashSet<>();
        s.add(new SignalInfo("ad_closed", Boolean.class));   // true: the player earned the reward
        s.add(new SignalInfo("ad_failed", String.class));
        s.add(new SignalInfo("consent_updated"));
        return s;
    }

    /** Asks for consent where the law needs it, then starts the SDK and preloads the first ad. */
    @UsedByGodot public void init(String unitId) {
        unit = unitId;
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> {
            if (started) return;
            started = true;
            askConsent(a);
            startSdk(a);   // the consent of an earlier session is enough to begin loading
        });
    }

    private void askConsent(Activity a) {
        UserMessagingPlatform.getConsentInformation(a).requestConsentInfoUpdate(a,
            new ConsentRequestParameters.Builder().build(),
            () -> UserMessagingPlatform.loadAndShowConsentFormIfRequired(a, e -> {
                if (e != null) Log.w(TAG, "consent form: " + e.getMessage());
                consentDone(a);
            }),
            e -> {
                Log.w(TAG, "consent info: " + e.getMessage());
                consentDone(a);
            });
    }

    private void consentDone(Activity a) {
        privacyRequired = UserMessagingPlatform.getConsentInformation(a).getPrivacyOptionsRequirementStatus()
            == ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED;
        startSdk(a);
        emitSignal("consent_updated");
    }

    private void startSdk(Activity a) {
        if (sdkStarted || !UserMessagingPlatform.getConsentInformation(a).canRequestAds()) return;
        sdkStarted = true;
        MobileAds.initialize(a, status -> a.runOnUiThread(() -> { sdkReady = true; load(a); }));
    }

    /** True when the player must be able to change the consent later (EEA, UK, Switzerland). */
    @UsedByGodot public boolean isPrivacyOptionsRequired() { return privacyRequired; }

    /** Opens the consent form again. */
    @UsedByGodot public void showPrivacyOptions() {
        final Activity a = getActivity();
        if (a == null) return;
        a.runOnUiThread(() -> UserMessagingPlatform.showPrivacyOptionsForm(a, e -> {
            if (e != null) {
                Log.w(TAG, "privacy options: " + e.getMessage());
                askConsent(a);   // loads the form again for the next press
                return;
            }
            ad = null;   // it was loaded under the old choice
            consentDone(a);
            load(a);
        }));
    }

    @UsedByGodot public boolean isReady() {
        return ad != null && SystemClock.elapsedRealtime() - loadedAt < AD_LIFETIME_MS;
    }

    /** Starts loading an ad unless one is ready or on its way. */
    @UsedByGodot public void loadAd() {
        final Activity a = getActivity();
        if (a != null) a.runOnUiThread(() -> load(a));
    }

    /** Shows the loaded ad; returns false when none is ready. Ends with ad_closed or ad_failed. */
    @UsedByGodot public boolean show() {
        final Activity a = getActivity();
        final RewardedAd cur = ad;
        if (a == null || cur == null || !isReady()) return false;
        ad = null;
        a.runOnUiThread(() -> {
            earned = false;
            cur.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override public void onAdDismissedFullScreenContent() { emitSignal("ad_closed", earned); load(a); }
                @Override public void onAdFailedToShowFullScreenContent(@NonNull AdError e) {
                    Log.w(TAG, "show failed: " + e.getMessage());
                    emitSignal("ad_failed", e.getMessage());
                    load(a);
                }
            });
            cur.show(a, reward -> earned = true);
        });
        return true;
    }

    private void load(Activity a) {
        if (!sdkReady || loading || isReady() || unit.isEmpty()
            || !UserMessagingPlatform.getConsentInformation(a).canRequestAds()) return;
        loading = true;
        RewardedAd.load(a, unit, new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
            @Override public void onAdLoaded(@NonNull RewardedAd r) {
                loadedAt = SystemClock.elapsedRealtime();
                ad = r;
                loading = false;
                Log.i(TAG, "rewarded ad loaded");
            }
            @Override public void onAdFailedToLoad(@NonNull LoadAdError e) {
                loading = false;
                Log.w(TAG, "load failed: " + e.getMessage());
            }
        });
    }
}
