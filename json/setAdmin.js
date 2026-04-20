const admin = require("firebase-admin");

// Path to your service account key JSON
const serviceAccount = require("./serviceAccountKey.json");

// Initialize Firebase Admin
admin.initializeApp({
  credential: admin.credential.cert(serviceAccount)
});

// Your admin user's UID
const adminUid = "pbu1Q1Wy98Qu75po7Y9ORwirmYF3";

admin.auth().setCustomUserClaims(adminUid, { isAdmin: true })
  .then(() => {
    console.log("Admin claim set successfully.");
    process.exit(0);
  })
  .catch((error) => {
    console.error("Error setting admin claim:", error);
    process.exit(1);
  });
  const createNotification = async ({ receiverId, senderId, type, appointmentId, message }) => {
  const timestamp = admin.firestore.FieldValue.serverTimestamp();
  
  
  await admin.firestore().collection('notifications').add({
    receiverId,
    senderId,
    type,
    appointmentId,
    message,
    timestamp: admin.firestore.Timestamp.now(),
  });
};
