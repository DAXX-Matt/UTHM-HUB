const {onRequest} = require("firebase-functions/v2/https");
const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
const crypto = require("crypto");
admin.initializeApp();

// EmailJS credentials. These live on the server only and are never
// shipped inside the app, so they can't be pulled out of the APK.
// For production, move these into environment config / Secret Manager:
//   firebase functions:secrets:set EMAILJS_ACCESS_TOKEN
// and read them with process.env.EMAILJS_ACCESS_TOKEN.
const EMAILJS = {
  serviceId: process.env.EMAILJS_SERVICE_ID || "service_9gf44s8",
  templateId: process.env.EMAILJS_TEMPLATE_ID || "template_u6jqnyl",
  userId: process.env.EMAILJS_USER_ID || "swfBwbcgMoxxCEeHR",
  accessToken: process.env.EMAILJS_ACCESS_TOKEN || "f3VcLJGxD0E_gTcLuHBjt",
};

// How long an emailed code stays valid.
const OTP_TTL_MINUTES = 5;

// Cryptographically secure 6-digit code (100000-999999).
function makeOtp() {
  return String(crypto.randomInt(100000, 1000000));
}

// Send the code through EmailJS's REST API.
async function sendOtpEmail(email, otp) {
  const res = await fetch("https://api.emailjs.com/api/v1.0/email/send", {
    method: "POST",
    headers: {"Content-Type": "application/json"},
    body: JSON.stringify({
      service_id: EMAILJS.serviceId,
      template_id: EMAILJS.templateId,
      user_id: EMAILJS.userId,
      accessToken: EMAILJS.accessToken,
      template_params: {
        email: email,
        passcode: otp,
        time: `${OTP_TTL_MINUTES} minutes`,
      },
    }),
  });
  if (!res.ok) {
    const detail = await res.text();
    throw new Error(`EmailJS failed (${res.status}): ${detail}`);
  }
}

// ============================================================
// 0a. POST { email }
//     Generates a secure OTP, stores it, and emails it. Runs a
//     short cooldown so the endpoint can't be used to spam an
//     inbox. Always returns ok:true so it can't be used to probe
//     which emails have accounts.
// ============================================================
exports.sendPasswordOtp = onRequest(async (req, res) => {
  try {
    if (req.method !== "POST") {
      return res.status(405).json({ok: false, error: "Method not allowed"});
    }
    const email = String((req.body || {}).email || "").trim().toLowerCase();
    if (!email || !email.includes("@")) {
      return res.status(400).json({ok: false, error: "Valid email required"});
    }

    // Only send to accounts that actually exist, but don't leak that
    // fact to the caller.
    let userExists = true;
    try {
      await admin.auth().getUserByEmail(email);
    } catch (e) {
      if (e.code === "auth/user-not-found") userExists = false;
      else throw e;
    }

    if (userExists) {
      const docRef = admin.firestore().collection("otps").doc(email);
      const existing = await docRef.get();

      // Rate limit: one code per 60 seconds.
      if (existing.exists) {
        const sentAt = existing.data().sentAt;
        const sentMs = sentAt ? sentAt.toDate().getTime() : 0;
        if (Date.now() - sentMs < 60 * 1000) {
          return res.status(429).json({
            ok: false,
            error: "Please wait a minute before requesting a new code.",
          });
        }
      }

      const otp = makeOtp();
      const expiry = new Date(Date.now() + OTP_TTL_MINUTES * 60 * 1000);
      await docRef.set({
        code: otp,
        expiry: admin.firestore.Timestamp.fromDate(expiry),
        sentAt: admin.firestore.FieldValue.serverTimestamp(),
        attempts: 0,
      });
      await sendOtpEmail(email, otp);
    }

    return res.json({ok: true});
  } catch (e) {
    return res.status(500).json({ok: false, error: e.message});
  }
});

// ============================================================
// 0b. POST { email, otp }
//     Checks a code without consuming it, so the "enter code"
//     screen can advance to the new-password screen. Limits
//     wrong guesses to stop brute-forcing.
// ============================================================
exports.verifyPasswordOtp = onRequest(async (req, res) => {
  try {
    if (req.method !== "POST") {
      return res.status(405).json({ok: false, error: "Method not allowed"});
    }
    const {email, otp} = req.body || {};
    const cleanEmail = String(email || "").trim().toLowerCase();
    if (!cleanEmail || !otp) {
      return res.status(400).json({ok: false, error: "Missing fields"});
    }

    const docRef = admin.firestore().collection("otps").doc(cleanEmail);
    const doc = await docRef.get();
    if (!doc.exists) {
      return res.status(400).json({ok: false, valid: false,
        error: "No code found. Request a new one."});
    }

    const data = doc.data();
    if ((data.attempts || 0) >= 5) {
      await docRef.delete();
      return res.status(429).json({ok: false, valid: false,
        error: "Too many attempts. Request a new code."});
    }

    const expiry = data.expiry ? data.expiry.toDate() : null;
    const matches = String(data.code) === String(otp) &&
      expiry && expiry > new Date();

    if (!matches) {
      await docRef.update({
        attempts: admin.firestore.FieldValue.increment(1),
      });
      return res.status(400).json({ok: false, valid: false,
        error: "Code is wrong or expired."});
    }

    return res.json({ok: true, valid: true});
  } catch (e) {
    return res.status(500).json({ok: false, error: e.message});
  }
});

// ============================================================
// 1. POST { email, otp, newPassword }
//    Verifies the OTP stored in Firestore, then updates the
//    user's password (forgot-password via email OTP).
// ============================================================
exports.resetPasswordWithOtp = onRequest(async (req, res) => {
  try {
    if (req.method !== "POST") {
      return res.status(405).json({ok: false, error: "Method not allowed"});
    }
    const {email, otp, newPassword} = req.body || {};
    if (!email || !otp || !newPassword) {
      return res.status(400).json({ok: false, error: "Missing fields"});
    }
    if (String(newPassword).length < 6) {
      return res
          .status(400)
          .json({ok: false, error: "Password must be at least 6 characters"});
    }

    const cleanEmail = String(email).trim().toLowerCase();
    const docRef = admin.firestore().collection("otps").doc(cleanEmail);
    const doc = await docRef.get();
    if (!doc.exists) {
      return res
          .status(400)
          .json({ok: false, error: "OTP not found. Request a new code."});
    }
    const data = doc.data();
    const expiry = data.expiry ? data.expiry.toDate() : null;
    if (String(data.code) !== String(otp) || !expiry || expiry < new Date()) {
      return res.status(400).json({ok: false, error: "OTP wrong or expired"});
    }

    const user = await admin.auth().getUserByEmail(cleanEmail);
    await admin.auth().updateUser(user.uid, {password: String(newPassword)});
    await docRef.delete(); // OTP is single-use

    return res.json({ok: true});
  } catch (e) {
    if (e.code === "auth/user-not-found") {
      return res
          .status(404)
          .json({ok: false, error: "No account found with this email"});
    }
    return res.status(500).json({ok: false, error: e.message});
  }
});

// ============================================================
// 2. PUSH NOTIFICATION for new chat messages.
//    Fires on every new message; sends an FCM notification to
//    the receiving participant's device.
// ============================================================
exports.notifyNewMessage = onDocumentCreated(
    "chats/{chatId}/messages/{messageId}",
    async (event) => {
      const snap = event.data;
      if (!snap) return null;
      const msg = snap.data();
      if (!msg || !msg.senderUid) return null;

      const chatId = event.params.chatId;
      const chatDoc = await admin
          .firestore()
          .collection("chats")
          .doc(chatId)
          .get();
      if (!chatDoc.exists) return null;

      const chat = chatDoc.data();
      const participants = chat.participants || [];
      const receiverUid = participants.find((p) => p !== msg.senderUid);
      if (!receiverUid) return null;

      const receiverDoc = await admin
          .firestore()
          .collection("users")
          .doc(receiverUid)
          .get();
      const token = receiverDoc.exists ? receiverDoc.data().fcmToken : null;
      if (!token) return null;

      const names = chat.participantNames || {};
      const senderName = names[msg.senderUid] || "New message";

      let body = (msg.message || "").toString();
      if (msg.type === "image") body = "📷 Photo";
      if (msg.type === "location") body = "📍 Location";
      if (body.length > 100) body = body.substring(0, 97) + "...";
      if (!body) return null;

      try {
        await admin.messaging().send({
          token: token,
          notification: {title: senderName, body: body},
          android: {priority: "high"},
        });
      } catch (e) {
        console.log("FCM send failed:", e.message);
      }
      return null;
    });
