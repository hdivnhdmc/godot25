package com.fxnl.launcher

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.util.Base64
import androidx.browser.customtabs.CustomTabsIntent
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import okhttp3.FormBody
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.security.MessageDigest
import java.security.SecureRandom

class MicrosoftAuthManager(private val context: Context) {

    companion object {
        // Public OAuth2 client ID (no client secret embedded — PKCE public client flow)
        private const val CLIENT_ID = "00000000402b5328"
        private const val REDIRECT_URI = "fxnl://auth/callback"
        private const val SCOPE = "XboxLive.signin offline_access"
        private const val AUTH_URL = "https://login.live.com/oauth20_authorize.srf"
        private const val TOKEN_URL = "https://login.live.com/oauth20_token.srf"
        private const val XBL_URL = "https://user.auth.xboxlive.com/user/authenticate"
        private const val XSTS_URL = "https://xsts.auth.xboxlive.com/xsts/authorize"
        private const val MC_LOGIN_URL = "https://api.minecraftservices.com/authentication/login_with_xbox"
        private const val MC_ENTITLEMENTS_URL = "https://api.minecraftservices.com/entitlements/mcstore"
        private const val MC_PROFILE_URL = "https://api.minecraftservices.com/minecraft/profile"
    }

    private val http = OkHttpClient()
    private var pendingCodeVerifier: String? = null
    private var pendingState: String? = null

    private val securePrefs by lazy {
        val masterKey = MasterKey.Builder(context)
            .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
            .build()
        EncryptedSharedPreferences.create(
            context,
            "fxnl_secure_accounts",
            masterKey,
            EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
            EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
        )
    }

    fun startPkceBrowserFlow(activity: Activity?): JSONObject {
        if (activity == null) {
            return JSONObject().put("started", false).put("error", "No active Android Activity")
        }
        val verifierBytes = ByteArray(32)
        SecureRandom().nextBytes(verifierBytes)
        val verifier = Base64.encodeToString(verifierBytes, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
        val digest = MessageDigest.getInstance("SHA-256").digest(verifier.toByteArray(Charsets.US_ASCII))
        val challenge = Base64.encodeToString(digest, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)

        val stateBytes = ByteArray(16)
        SecureRandom().nextBytes(stateBytes)
        val state = Base64.encodeToString(stateBytes, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)

        pendingCodeVerifier = verifier
        pendingState = state

        val uri = Uri.parse(AUTH_URL).buildUpon()
            .appendQueryParameter("client_id", CLIENT_ID)
            .appendQueryParameter("response_type", "code")
            .appendQueryParameter("redirect_uri", REDIRECT_URI)
            .appendQueryParameter("scope", SCOPE)
            .appendQueryParameter("code_challenge", challenge)
            .appendQueryParameter("code_challenge_method", "S256")
            .appendQueryParameter("state", state)
            .build()

        val customTabs = CustomTabsIntent.Builder().build()
        customTabs.intent.addFlags(Intent.FLAG_ACTIVITY_NO_HISTORY)
        customTabs.launchUrl(activity, uri)
        DiagnosticLogger.info("MicrosoftAuth", "Launched Chrome Custom Tab for Microsoft OAuth PKCE")

        return JSONObject().apply {
            put("started", true)
            put("auth_url", uri.toString())
            put("status", "AWAITING_CALLBACK")
        }
    }

    fun handleRedirectCallback(callbackUri: Uri): JSONObject {
        val error = callbackUri.getQueryParameter("error")
        if (!error.isNullOrEmpty()) {
            val desc = callbackUri.getQueryParameter("error_description") ?: error
            DiagnosticLogger.error("MicrosoftAuth", "OAuth error returned: $desc")
            return JSONObject().put("authenticated", false).put("error", desc)
        }
        val state = callbackUri.getQueryParameter("state")
        if (state != pendingState) {
            return JSONObject().put("authenticated", false).put("error", "OAuth state mismatch")
        }
        val code = callbackUri.getQueryParameter("code")
            ?: return JSONObject().put("authenticated", false).put("error", "Missing authorization code")
        val verifier = pendingCodeVerifier
            ?: return JSONObject().put("authenticated", false).put("error", "Missing PKCE verifier")

        return exchangeCodeForMinecraftProfile(code, verifier)
    }

    private fun exchangeCodeForMinecraftProfile(code: String, verifier: String): JSONObject {
        // 1. Exchange code for Microsoft OAuth token
        val form = FormBody.Builder()
            .add("client_id", CLIENT_ID)
            .add("code", code)
            .add("redirect_uri", REDIRECT_URI)
            .add("grant_type", "authorization_code")
            .add("code_verifier", verifier)
            .build()
        val msResp = executeJsonPost(TOKEN_URL, form)
        val msAccessToken = msResp.optString("access_token")
        val msRefreshToken = msResp.optString("refresh_token")
        if (msAccessToken.isEmpty()) {
            return JSONObject().put("authenticated", false).put("error", "Microsoft token exchange failed")
        }

        // 2. Authenticate with Xbox Live
        val xblBody = JSONObject().apply {
            put("Properties", JSONObject().apply {
                put("AuthMethod", "RPS")
                put("SiteName", "user.auth.xboxlive.com")
                put("RpsTicket", "d=$msAccessToken")
            })
            put("RelyingParty", "http://auth.xboxlive.com")
            put("TokenType", "JWT")
        }
        val xblResp = executeJsonPost(XBL_URL, xblBody)
        val xblToken = xblResp.optString("Token")
        val uhs = xblResp.optJSONObject("DisplayClaims")
            ?.optJSONArray("xui")?.optJSONObject(0)?.optString("uhs") ?: ""
        if (xblToken.isEmpty() || uhs.isEmpty()) {
            return JSONObject().put("authenticated", false).put("error", "Xbox Live authentication failed")
        }

        // 3. Exchange XBL token for XSTS token
        val xstsBody = JSONObject().apply {
            put("Properties", JSONObject().apply {
                put("SandboxId", "RETAIL")
                put("UserTokens", JSONArray().put(xblToken))
            })
            put("RelyingParty", "rp://api.minecraftservices.com/")
            put("TokenType", "JWT")
        }
        val xstsResp = executeJsonPost(XSTS_URL, xstsBody)
        val xstsToken = xstsResp.optString("Token")
        if (xstsToken.isEmpty()) {
            return JSONObject().put("authenticated", false).put("error", "XSTS authorization failed")
        }

        // 4. Authenticate with Minecraft Services
        val mcLoginBody = JSONObject().put("identityToken", "XBL3.0 x=$uhs;$xstsToken")
        val mcResp = executeJsonPost(MC_LOGIN_URL, mcLoginBody)
        val mcToken = mcResp.optString("access_token")
        val expiresIn = mcResp.optLong("expires_in", 86400L)
        if (mcToken.isEmpty()) {
            return JSONObject().put("authenticated", false).put("error", "Minecraft token exchange failed")
        }

        // 5. Verify Minecraft ownership entitlements
        val entReq = Request.Builder()
            .url(MC_ENTITLEMENTS_URL)
            .addHeader("Authorization", "Bearer $mcToken")
            .get()
            .build()
        val entJson = http.newCall(entReq).execute().use { JSONObject(it.body?.string() ?: "{}") }
        val items = entJson.optJSONArray("items") ?: JSONArray()
        if (items.length() == 0) {
            return JSONObject().put("authenticated", false).put("error", "Account does not own Minecraft: Java Edition")
        }

        // 6. Fetch Minecraft profile (UUID & username)
        val profReq = Request.Builder()
            .url(MC_PROFILE_URL)
            .addHeader("Authorization", "Bearer $mcToken")
            .get()
            .build()
        val profJson = http.newCall(profReq).execute().use { JSONObject(it.body?.string() ?: "{}") }
        val uuid = profJson.optString("id")
        val username = profJson.optString("name")
        if (uuid.isEmpty() || username.isEmpty()) {
            return JSONObject().put("authenticated", false).put("error", "Failed to load Minecraft profile")
        }

        val expiresAt = System.currentTimeMillis() + (expiresIn * 1000L)
        saveAccountSecurely(uuid, username, mcToken, msRefreshToken, expiresAt)
        DiagnosticLogger.info("MicrosoftAuth", "Authenticated licensed Minecraft account: $username")

        return JSONObject().apply {
            put("authenticated", true)
            put("uuid", uuid)
            put("username", username)
            put("expires_at", expiresAt)
            put("account_type", "msa")
        }
    }

    private fun saveAccountSecurely(uuid: String, username: String, mcToken: String, refreshToken: String, expiresAt: Long) {
        val accountsJson = JSONObject(securePrefs.getString("accounts_map", "{}") ?: "{}")
        val entry = JSONObject().apply {
            put("uuid", uuid)
            put("username", username)
            put("mc_token", mcToken)
            put("refresh_token", refreshToken)
            put("expires_at", expiresAt)
            put("account_type", "msa")
        }
        accountsJson.put(uuid, entry)
        securePrefs.edit()
            .putString("accounts_map", accountsJson.toString())
            .putString("active_uuid", uuid)
            .apply()
    }

    fun getActiveAccountPublic(): JSONObject? {
        val activeUuid = securePrefs.getString("active_uuid", null) ?: return null
        val accountsJson = JSONObject(securePrefs.getString("accounts_map", "{}") ?: "{}")
        val entry = accountsJson.optJSONObject(activeUuid) ?: return null
        val expiresAt = entry.optLong("expires_at", 0L)
        return JSONObject().apply {
            put("uuid", entry.optString("uuid"))
            put("username", entry.optString("username"))
            put("expires_at", expiresAt)
            put("expired", System.currentTimeMillis() > expiresAt)
            put("account_type", entry.optString("account_type", "msa"))
        }
    }

    fun getActiveAccessToken(): String? {
        val activeUuid = securePrefs.getString("active_uuid", null) ?: return null
        val accountsJson = JSONObject(securePrefs.getString("accounts_map", "{}") ?: "{}")
        val entry = accountsJson.optJSONObject(activeUuid) ?: return null
        val expiresAt = entry.optLong("expires_at", 0L)
        if (System.currentTimeMillis() > expiresAt) return null
        return entry.optString("mc_token", null)
    }

    fun logout(uuid: String? = null): Boolean {
        if (uuid.isNullOrEmpty()) {
            securePrefs.edit().remove("active_uuid").remove("accounts_map").apply()
        } else {
            val accountsJson = JSONObject(securePrefs.getString("accounts_map", "{}") ?: "{}")
            accountsJson.remove(uuid)
            val editor = securePrefs.edit().putString("accounts_map", accountsJson.toString())
            if (securePrefs.getString("active_uuid", null) == uuid) {
                editor.remove("active_uuid")
            }
            editor.apply()
        }
        DiagnosticLogger.info("MicrosoftAuth", "Cleared account session")
        return true
    }

    private fun executeJsonPost(url: String, form: FormBody): JSONObject {
        val req = Request.Builder().url(url).post(form).build()
        return http.newCall(req).execute().use { JSONObject(it.body?.string() ?: "{}") }
    }

    private fun executeJsonPost(url: String, body: JSONObject): JSONObject {
        val reqBody = body.toString().toRequestBody("application/json; charset=utf-8".toMediaType())
        val req = Request.Builder()
            .url(url)
            .addHeader("Accept", "application/json")
            .post(reqBody)
            .build()
        return http.newCall(req).execute().use { JSONObject(it.body?.string() ?: "{}") }
    }
}
