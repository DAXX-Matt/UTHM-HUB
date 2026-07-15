const {onRequest} = require("firebase-functions/v2/https");
const {onDocumentCreated} = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
admin.initializeApp();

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

    const cleanEmail = String(email).trim();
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
