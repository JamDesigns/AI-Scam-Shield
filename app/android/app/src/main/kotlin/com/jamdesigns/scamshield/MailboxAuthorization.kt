package com.jamdesigns.scamshield

import android.accounts.Account
import android.app.Activity
import android.content.Intent
import android.net.Uri
import com.google.android.gms.auth.api.identity.AuthorizationRequest as GoogleAuthorizationRequest
import com.google.android.gms.auth.api.identity.AuthorizationResult as GoogleAuthorizationResult
import com.google.android.gms.auth.api.identity.Identity
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Scope
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import net.openid.appauth.AuthorizationException
import net.openid.appauth.AuthorizationRequest
import net.openid.appauth.AuthorizationResponse
import net.openid.appauth.AuthorizationService
import net.openid.appauth.AuthorizationServiceConfiguration
import net.openid.appauth.GrantTypeValues
import net.openid.appauth.ResponseTypeValues
import net.openid.appauth.TokenRequest
import java.util.UUID

/**
 * Explicit, read-only mailbox authorization, independent of Premium sign-in.
 * No mailbox identity, access token or OAuth response is persisted or logged.
 * No Firebase, GoogleSignIn, revokeAccess, signOut or offline access calls.
 *
 * The owner forwards activity results and calls dispose when destroying the
 * Flutter engine/activity. A lost process deliberately loses this connection.
 */
class MailboxAuthorization(
    private val activity: Activity,
    messenger: BinaryMessenger,
) {
    private enum class Provider { GOOGLE, MICROSOFT, YAHOO }

    private class Pending(
        val provider: Provider,
        val result: MethodChannel.Result,
        var microsoftRequest: AuthorizationRequest? = null,
    )

    private val channel = MethodChannel(messenger, CHANNEL)
    private val googleClient = Identity.getAuthorizationClient(activity)
    private var microsoftService: AuthorizationService? = null
    private var pending: Pending? = null
    private var disposed = false

    init {
        channel.setMethodCallHandler(::handleCall)
    }

    private fun handleCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method !in setOf("authorizeGoogle", "authorizeMicrosoft", "authorizeYahoo")) {
            result.notImplemented()
            return
        }
        if (disposed || activity.isFinishing || activity.isDestroyed) {
            result.error("mailbox_disposed", null, null)
            return
        }
        if (pending != null) {
            result.error("mailbox_busy", null, null)
            return
        }
        when (call.method) {
            "authorizeGoogle" -> authorizeGoogle(call, result)
            "authorizeMicrosoft" -> authorizeExternal(call, result, Provider.MICROSOFT)
            "authorizeYahoo" -> authorizeExternal(call, result, Provider.YAHOO)
        }
    }

    private fun authorizeGoogle(call: MethodCall, result: MethodChannel.Result) {
        val accountValue = (call.arguments as? Map<*, *>)?.get("account")
        if (accountValue != null &&
            (accountValue !is String || accountValue.length !in 3..320 ||
                accountValue.any { it.isISOControl() || it.isWhitespace() } ||
                !accountValue.contains('@'))
        ) {
            result.error("mailbox_authorization_failed", null, null)
            return
        }
        val operation = Pending(Provider.GOOGLE, result)
        pending = operation
        try {
            val builder = GoogleAuthorizationRequest.builder()
                .setRequestedScopes(listOf(Scope(GMAIL_READ_SCOPE)))
            if (accountValue is String) {
                builder.setAccount(Account(accountValue, "com.google"))
            }
            googleClient.authorize(builder.build())
                .addOnSuccessListener { authorization ->
                    if (!isCurrent(operation)) return@addOnSuccessListener
                    if (authorization.hasResolution()) {
                        val resolution = authorization.pendingIntent
                        if (resolution == null) {
                            fail(operation, "mailbox_authorization_failed")
                        } else {
                            try {
                                @Suppress("DEPRECATION")
                                activity.startIntentSenderForResult(
                                    resolution.intentSender, GOOGLE_REQUEST_CODE,
                                    null, 0, 0, 0,
                                )
                            } catch (_: Exception) {
                                fail(operation, "mailbox_authorization_failed")
                            }
                        }
                    } else {
                        completeGoogle(operation, authorization)
                    }
                }
                .addOnFailureListener { error ->
                    if (error is ApiException && error.statusCode == CommonStatusCodes.CANCELED) {
                        fail(operation, "mailbox_cancelled")
                    } else {
                        fail(operation, "mailbox_authorization_failed")
                    }
                }
        } catch (_: Exception) {
            fail(operation, "mailbox_authorization_failed")
        }
    }

    private fun completeGoogle(operation: Pending, authorization: GoogleAuthorizationResult) {
        if (!authorization.grantedScopes.contains(GMAIL_READ_SCOPE)) {
            fail(operation, "mailbox_scope_denied")
            return
        }
        val token = authorization.accessToken
        if (!validToken(token)) {
            fail(operation, "mailbox_authorization_failed")
            return
        }
        succeed(operation, mapOf("accessToken" to token))
    }

    private fun authorizeExternal(call: MethodCall, result: MethodChannel.Result, provider: Provider) {
        val clientId = (call.arguments as? Map<*, *>)?.get("clientId")
        val yahoo = provider == Provider.YAHOO
        if (clientId !is String || !(if (yahoo) Regex("^[A-Za-z0-9._~-]{8,2048}$").matches(clientId) else validClientId(clientId))) {
            result.error("mailbox_not_configured", null, null)
            return
        }
        val operation = Pending(provider, result)
        pending = operation
        try {
            val configuration = AuthorizationServiceConfiguration(
                Uri.parse(if (yahoo) YAHOO_AUTHORIZATION_ENDPOINT else MICROSOFT_AUTHORIZATION_ENDPOINT),
                Uri.parse(if (yahoo) YAHOO_TOKEN_ENDPOINT else MICROSOFT_TOKEN_ENDPOINT),
            )
            val request = AuthorizationRequest.Builder(
                configuration, clientId, ResponseTypeValues.CODE, Uri.parse(if (yahoo) YAHOO_REDIRECT else MICROSOFT_REDIRECT),
            )
                .setScope(if (yahoo) "openid email mail-r" else MICROSOFT_READ_SCOPE)
                .setPrompt(if (yahoo) "consent" else "select_account")
                .build()
            // AppAuth creates an unpredictable state and PKCE verifier. Refuse
            // downgrade to plaintext even on an unsupported runtime/provider.
            if (request.state.isNullOrEmpty() || request.codeVerifier.isNullOrEmpty() ||
                request.codeVerifierChallengeMethod != "S256"
            ) {
                fail(operation, "mailbox_authorization_failed")
                return
            }
            operation.microsoftRequest = request
            val service = microsoftService ?: AuthorizationService(activity).also {
                microsoftService = it
            }
            @Suppress("DEPRECATION")
            activity.startActivityForResult(
                service.getAuthorizationRequestIntent(request), if (yahoo) YAHOO_REQUEST_CODE else MICROSOFT_REQUEST_CODE,
            )
        } catch (_: Exception) {
            fail(operation, "mailbox_authorization_failed")
        }
    }

    /** Returns true only for this feature's reserved activity result codes. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode !in setOf(GOOGLE_REQUEST_CODE, MICROSOFT_REQUEST_CODE, YAHOO_REQUEST_CODE)) return false
        val operation = pending ?: return true
        val expected = when (requestCode) {
            GOOGLE_REQUEST_CODE -> Provider.GOOGLE
            YAHOO_REQUEST_CODE -> Provider.YAHOO
            else -> Provider.MICROSOFT
        }
        if (operation.provider != expected || disposed) return true
        if (resultCode != Activity.RESULT_OK || data == null) {
            fail(operation, "mailbox_cancelled")
            return true
        }
        try {
            if (operation.provider == Provider.GOOGLE) {
                completeGoogle(operation, googleClient.getAuthorizationResultFromIntent(data))
            } else {
                completeMicrosoft(operation, data)
            }
        } catch (error: ApiException) {
            fail(operation, if (error.statusCode == CommonStatusCodes.CANCELED)
                "mailbox_cancelled" else "mailbox_authorization_failed")
        } catch (_: Exception) {
            fail(operation, "mailbox_authorization_failed")
        }
        return true
    }

    private fun completeMicrosoft(operation: Pending, data: Intent) {
        val response = AuthorizationResponse.fromIntent(data)
        val authorizationError = AuthorizationException.fromIntent(data)
        val request = operation.microsoftRequest
        val service = microsoftService
        if (response == null || authorizationError != null || request == null || service == null ||
            response.state != request.state || response.authorizationCode.isNullOrEmpty()
        ) {
            fail(operation, "mailbox_authorization_failed")
            return
        }
        // Use the original in-memory request, not credentials/configuration
        // deserialized from the returned intent, when exchanging the code.
        val exchange = TokenRequest.Builder(request.configuration, request.clientId)
            .setGrantType(GrantTypeValues.AUTHORIZATION_CODE)
            .setAuthorizationCode(response.authorizationCode)
            .setRedirectUri(request.redirectUri)
            .setCodeVerifier(request.codeVerifier)
            .build()
        service.performTokenRequest(exchange) { tokenResponse, tokenError ->
            activity.runOnUiThread {
                if (!isCurrent(operation)) return@runOnUiThread
                if (tokenError != null || tokenResponse == null ||
                    !validToken(tokenResponse.accessToken) ||
                    !tokenResponse.tokenType.equals("Bearer", ignoreCase = true)
                ) {
                    fail(operation, "mailbox_authorization_failed")
                    return@runOnUiThread
                }
                // An absent response scope means the requested scope (RFC6749).
                val scopes = tokenResponse.scope?.split(' ')?.filter { it.isNotBlank() }
                if (scopes != null && scopes.none {
                        if (operation.provider == Provider.YAHOO) it == "mail-r"
                        else it == MICROSOFT_READ_SCOPE || it.equals("Mail.Read", ignoreCase = true)
                    }
                ) {
                    fail(operation, "mailbox_scope_denied")
                    return@runOnUiThread
                }
                val expiresAt = tokenResponse.accessTokenExpirationTime
                if (expiresAt != null && expiresAt <= System.currentTimeMillis()) {
                    fail(operation, "mailbox_authorization_failed")
                    return@runOnUiThread
                }
                val payload = mutableMapOf<String, Any>("accessToken" to tokenResponse.accessToken!!)
                if (expiresAt != null) payload["expiresAt"] = expiresAt
                succeed(operation, payload)
            }
        }
    }

    private fun isCurrent(operation: Pending) = !disposed && pending === operation

    private fun fail(operation: Pending, code: String) {
        if (!isCurrent(operation)) return
        pending = null
        operation.microsoftRequest = null
        operation.result.error(code, null, null)
    }

    private fun succeed(operation: Pending, payload: Map<String, Any?>) {
        if (!isCurrent(operation)) return
        pending = null
        operation.microsoftRequest = null
        operation.result.success(payload)
    }

    fun dispose() {
        if (disposed) return
        val operation = pending
        pending = null
        disposed = true
        operation?.microsoftRequest = null
        operation?.result?.error("mailbox_disposed", null, null)
        channel.setMethodCallHandler(null)
        microsoftService?.dispose()
        microsoftService = null
    }

    companion object {
        const val CHANNEL = "com.jamdesigns.scamshield/mailbox_authorization"
        const val GOOGLE_REQUEST_CODE = 4402
        const val MICROSOFT_REQUEST_CODE = 4403
        const val YAHOO_REQUEST_CODE = 4404
        const val GMAIL_READ_SCOPE = "https://www.googleapis.com/auth/gmail.readonly"
        const val MICROSOFT_READ_SCOPE = "https://graph.microsoft.com/Mail.Read"
        const val MICROSOFT_REDIRECT = "com.jamdesigns.scamshield.mailbox:/oauth2redirect"
        const val YAHOO_REDIRECT = "com.jamdesigns.scamshield.mailbox:/yahoo/oauth2redirect"
        private const val YAHOO_AUTHORIZATION_ENDPOINT = "https://api.login.yahoo.com/oauth2/request_auth"
        private const val YAHOO_TOKEN_ENDPOINT = "https://api.login.yahoo.com/oauth2/get_token"
        private const val MICROSOFT_AUTHORIZATION_ENDPOINT =
            "https://login.microsoftonline.com/common/oauth2/v2.0/authorize"
        private const val MICROSOFT_TOKEN_ENDPOINT =
            "https://login.microsoftonline.com/common/oauth2/v2.0/token"

        private fun validToken(token: String?): Boolean =
            !token.isNullOrBlank() && token.length <= 32768 && token.none { it.isISOControl() || it.isWhitespace() }

        private fun validClientId(value: String): Boolean = try {
            value.length == 36 && UUID.fromString(value).toString().equals(value, ignoreCase = true)
        } catch (_: IllegalArgumentException) {
            false
        }
    }
}
