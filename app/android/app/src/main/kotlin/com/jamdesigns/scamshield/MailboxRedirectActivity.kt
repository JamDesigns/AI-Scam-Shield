package com.jamdesigns.scamshield

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import net.openid.appauth.RedirectUriReceiverActivity

/** Android ignores path filters on authority-less URIs. Check before AppAuth. */
class MailboxRedirectActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val uri = intent?.data
        if (intent?.action == Intent.ACTION_VIEW && uri != null &&
            uri.toString().length <= 32768 && uri.isHierarchical &&
            uri.scheme == "com.jamdesigns.scamshield.mailbox" &&
            uri.encodedAuthority == null && uri.path in setOf("/oauth2redirect", "/yahoo/oauth2redirect") &&
            uri.fragment == null &&
            uri.getQueryParameters("code").size <= 1 &&
            uri.getQueryParameters("state").size <= 1 &&
            uri.getQueryParameters("error").size <= 1
        ) {
            // The receiver is private. State and the original PKCE verifier
            // are still checked by AppAuth and MailboxAuthorization.
            startActivity(Intent(this, RedirectUriReceiverActivity::class.java)
                .setData(uri).addFlags(Intent.FLAG_ACTIVITY_NO_ANIMATION))
        }
        finish()
    }
}
