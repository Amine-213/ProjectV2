// server.js
const express = require("express");
const admin = require("firebase-admin");
const bodyParser = require("body-parser");

// Load your service account key
const serviceAccount = require("./serviceAccountKey.json");

// Initialize Firebase Admin
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount),
});

const app = express();
app.use(bodyParser.json());

// ================= DELETE USER ENDPOINT =================
app.post("/deleteUser", async (req, res) => {
  const { uid } = req.body;

  if (!uid) {
    return res.status(400).send({ success: false, error: "UID is required" });
  }

  try {
    // Delete from Firebase Auth
    await admin.auth().deleteUser(uid);

    // Delete from Firestore
    await admin.firestore().collection("users").doc(uid).delete();

    res.status(200).send({ success: true, message: `User ${uid} deleted` });
  } catch (error) {
    console.error("Error deleting user:", error);
    res.status(500).send({ success: false, error: error.message });
  }
});

// ================= START SERVER =================
const PORT = 3000;
app.listen(PORT, () => {
  console.log(`✅ Admin backend running on port ${PORT}`);
});
