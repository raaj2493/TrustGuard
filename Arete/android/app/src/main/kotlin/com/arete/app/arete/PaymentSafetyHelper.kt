package com.arete.app.arete

import android.content.Context
import android.os.SystemClock
import java.util.Locale

/**
 * Single authoritative protection guard for UPI, banking, payment gateways,
 * system app choosers, and NPCI PIN overlays.
 *
 * Ensures Focus Shield, ReGain limits, and floating overlays NEVER block or
 * obscure online UPI/banking transactions ("Screen overlay detected" / tapjacking).
 */
object PaymentSafetyHelper {

    private const val PAYMENT_COOLDOWN_MS = 60_000L

    @Volatile
    private var lastPaymentActivityAtMs: Long = 0L

    val UPI_AND_BANKING_PACKAGES = setOf(
        // Major Indian UPI & Wallets
        "com.google.android.apps.nbu.paisa.user",     // Google Pay (Tez)
        "com.google.android.apps.nbu.paisa.merchant", // GPay Business
        "com.google.android.apps.walletnfcrel",       // Google Wallet
        "net.one97.paytm",                            // Paytm
        "net.one97.paytm.merchant",
        "com.paytm.merchants",
        "com.paytm.paymentsbank",
        "com.phonepe.app",                            // PhonePe
        "com.phonepe.app.business",
        "com.phonepe.app.lite",
        "com.phonepe.simulator",
        "in.org.npci.upiapp",                         // BHIM UPI
        "com.npci.bhim",
        "org.npci.upi.security.pinactivitycomponent", // NPCI Common Library PIN
        "com.dreamplug.androidapp",                   // CRED (official Play Store ID)
        "com.cred.club",
        "in.amazon.mShop.android.shopping",           // Amazon Pay
        "com.fampay.in",                              // FamPay
        "com.fampay.app",
        "money.super.payments",                       // super.money
        "com.naviapp",                                // Navi
        "com.navi.finance",
        "indwin.c3.shareapp",                         // Slice
        "org.runnershigh.slice",
        "money.jupiter",                              // Jupiter
        "money.fi.banking",                           // Fi Money
        "com.mobikwik_new",                           // MobiKwik
        "com.freecharge.android",                     // FreeCharge
        "com.bharatpe.app",                           // BharatPe
        "com.bharatpe.postpe",
        "com.khatabook.app",
        "com.myairtelapp",                            // Airtel Thanks / Payments Bank
        "com.jio.myjio",
        "com.jio.finance",
        "com.tatadigital.tcp",                        // Tata Neu UPI
        "com.miui.tsmclient",                         // Mi Pay / Xiaomi Pay
        "com.samsung.android.spay",                   // Samsung Pay / Wallet
        "com.razorpay.payments",
        "com.payu.in",

        // Major Indian & Global Banking Apps
        "com.sbi.lotusintouch",                       // YONO SBI
        "com.sbi.sbifreedomplus",                     // SBI YONO Lite
        "com.sbi.upi",                                // BHIM SBI Pay
        "com.csam.icici.bank.imobile",                // iMobile Pay ICICI
        "com.icicibank.pockets",
        "com.snapwork.hdfc",                          // HDFC Bank
        "com.hdfc.payzapp",                           // HDFC PayZapp
        "com.hdfcbank.android.now",
        "com.enstage.wibmo.hdfc",
        "com.axis.mobile",                            // Axis Mobile
        "com.freecharge.axis",
        "com.msf.kbank.mobile",                       // Kotak Bank
        "com.kotak811app.android",                    // Kotak811
        "com.kotak.bank.kmb",
        "com.bankofbaroda.mconnect",                  // bob World
        "com.pnb.pnbone",                             // PNB ONE
        "com.canarabank.mobility",                    // Canara ai1
        "com.unionbank.ecommerce.mobile.android",     // Union Bank Vyom
        "com.indusind.indie",                         // INDIE by IndusInd
        "com.indusind.mpassbook",
        "com.idfcfirstbank.optimus",                  // IDFC FIRST Bank
        "com.rblbank.mobank",                         // RBL MoBank
        "com.yesbank.yesmobile",                      // YES PAY / iris
        "com.aubank.aupay",                           // AU 0101
        "com.fedmobile",                              // FedMobile
        "com.infrasofttech.centralbank",              // Cent Mobile
        "com.lcode.ucobanking",                       // UCO mBanking Plus
        "com.fss.ippbps",                             // IPPB Mobile Banking
        "com.postinfo.ippb",
        "com.hsbc.hsbcindia",
        "com.scb.breezemobile.in",
        "com.citi.citimobile"
    )

    private val SYSTEM_CHOOSER_OR_AUTH_PACKAGES = setOf(
        "com.android.intentresolver",
        "com.miui.resolver",
        "com.android.biometric",
        "com.google.android.permissioncontroller",
        "com.android.permissioncontroller",
        "com.google.android.packageinstaller",
        "com.android.packageinstaller",
        "com.miui.securitycenter",
        "com.miui.guardprovider",
        "com.miui.securityadd",
        "com.lbe.security.miui",
        "com.samsung.android.authfw",
        "com.samsung.android.samsungpass",
        "com.samsung.android.samsungpassautofill",
        "com.coloros.safecenter",
        "com.oplus.safecenter",
        "com.vivo.permissionmanager",
        "com.google.android.gms.auth"
    )

    fun isBankingOrUpiApp(packageName: String?): Boolean {
        if (packageName.isNullOrBlank()) return false
        if (UPI_AND_BANKING_PACKAGES.contains(packageName)) return true
        val lower = packageName.lowercase(Locale.ROOT)
        if (lower.startsWith("org.npci.") || lower.startsWith("in.org.npci.")) return true
        return lower.contains("upi") ||
            lower.contains("npci") ||
            lower.contains("paisa") ||
            lower.contains("paytm") ||
            lower.contains("phonepe") ||
            lower.contains("gpay") ||
            lower.contains(".tez") ||
            lower.contains("bhim") ||
            lower.contains("payzapp") ||
            lower.contains("fampay") ||
            lower.contains("bharatpe") ||
            lower.contains("razorpay") ||
            lower.contains("cashfree") ||
            lower.contains("juspay") ||
            lower.contains("billdesk") ||
            lower.contains("imobile") ||
            lower.contains("lotusintouch") ||
            lower.contains("bobworld") ||
            lower.contains("kotak") ||
            lower.contains("hdfc") ||
            lower.contains("icici") ||
            lower.contains("yono") ||
            (lower.contains("bank") &&
                !lower.contains("powerbank") &&
                !lower.contains("wordbank") &&
                !lower.contains("game"))
    }

    fun isPaymentOrUpiActivityClass(activityClassName: String?): Boolean {
        if (activityClassName.isNullOrBlank()) return false
        val cls = activityClassName.lowercase(Locale.ROOT)
        return cls.contains("org.npci") ||
            cls.contains(".npci.") ||
            cls.contains("pinactivity") ||
            cls.contains("pinpad") ||
            cls.contains("clservices") ||
            cls.contains("indiaupi") ||
            cls.contains(".upi.") ||
            cls.contains("upiactivity") ||
            cls.contains("upipayment") ||
            cls.contains("upicollect") ||
            cls.contains("upiintent") ||
            cls.contains("tapandpay") ||
            cls.contains("sendmoney") ||
            cls.contains("qrpay") ||
            cls.contains("scanpay") ||
            cls.contains("merchantpay") ||
            cls.contains("mandate") ||
            cls.contains("autopay") ||
            cls.contains("securepin") ||
            cls.contains("mpin") ||
            cls.contains("threeds") ||
            cls.contains("acsactivity") ||
            cls.contains("payment") ||
            cls.contains("checkout") ||
            cls.contains("razorpay") ||
            cls.contains("cashfree") ||
            cls.contains("juspay") ||
            cls.contains("payu") ||
            cls.contains("billdesk") ||
            cls.contains("ccavenue") ||
            cls.contains("paytm.pgsdk") ||
            cls.contains("phonepe.intent") ||
            cls.contains("biometric") ||
            cls.contains("fingerprint") ||
            cls.contains("resolveractivity")
    }

    fun isPaymentOrUpiContext(
        packageName: String?,
        activityClassName: String? = null
    ): Boolean {
        return isBankingOrUpiApp(packageName) || isPaymentOrUpiActivityClass(activityClassName)
    }

    fun isSystemChooserOrAuth(
        packageName: String?,
        activityClassName: String? = null
    ): Boolean {
        if (packageName.isNullOrBlank()) return false
        if (SYSTEM_CHOOSER_OR_AUTH_PACKAGES.contains(packageName)) return true
        val cls = activityClassName?.lowercase(Locale.ROOT) ?: ""
        if (packageName == "android" && (cls.contains("resolver") || cls.contains("chooser") || cls.contains("biometric"))) {
            return true
        }
        if (packageName == "com.google.android.gms" &&
            (cls.isBlank() ||
                cls.contains("wallet") ||
                cls.contains("pay") ||
                cls.contains("tapandpay") ||
                cls.contains("fido") ||
                cls.contains("auth") ||
                cls.contains("credential") ||
                cls.contains("autofill") ||
                cls.contains("chimera") ||
                cls.contains("gms"))
        ) {
            return true
        }
        return false
    }

    fun markPaymentInteractionNow() {
        lastPaymentActivityAtMs = SystemClock.elapsedRealtime()
    }

    fun clearPaymentCooldown() {
        lastPaymentActivityAtMs = 0L
    }

    fun isInPaymentCooldown(): Boolean {
        val last = lastPaymentActivityAtMs
        if (last <= 0L) return false
        return (SystemClock.elapsedRealtime() - last) in 0L until PAYMENT_COOLDOWN_MS
    }

    fun shouldSuppressOverlays(
        packageName: String?,
        activityClassName: String? = null
    ): Boolean {
        return isPaymentOrUpiContext(packageName, activityClassName) ||
            isSystemChooserOrAuth(packageName, activityClassName) ||
            isInPaymentCooldown()
    }

    fun isProtectedSystemOrUpi(context: Context, packageName: String?): Boolean {
        if (packageName.isNullOrBlank()) return true
        if (isBankingOrUpiApp(packageName)) return true
        if (SYSTEM_CHOOSER_OR_AUTH_PACKAGES.contains(packageName)) return true
        if (ScreenTimeHelper.isExcluded(context, packageName)) return true
        return false
    }
}
