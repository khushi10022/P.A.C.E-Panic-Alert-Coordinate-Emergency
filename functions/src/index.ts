import * as admin from "firebase-admin";
import { onDocumentCreated, onDocumentUpdated } from "firebase-functions/v2/firestore";
import { logger } from "firebase-functions";

admin.initializeApp();

const db = admin.firestore();

interface GuardianTarget {
  uid?: string;
  fcmToken?: string;
  phone: string;
  name: string;
}

/**
 * Resolve emergency contacts for a user and match any registered app users
 * by phone number so we can send FCM push notifications and grant read access.
 */
async function resolveGuardianTargets(userId: string): Promise<GuardianTarget[]> {
  const contactsSnap = await db
    .collection("users")
    .doc(userId)
    .collection("contacts")
    .get();

  const targets: GuardianTarget[] = [];

  for (const doc of contactsSnap.docs) {
    const contact = doc.data();
    const phone = String(contact.phone ?? "").trim();
    const name = String(contact.name ?? "Guardian");
    if (!phone) continue;

    const target: GuardianTarget = { phone, name };

    // Attempt to find a registered P.A.C.E. user with this phone number
    const matchedUsers = await db
      .collection("users")
      .where("phone", "==", phone)
      .limit(1)
      .get();

    if (!matchedUsers.empty) {
      const userDoc = matchedUsers.docs[0];
      const userData = userDoc.data();
      target.uid = userDoc.id;
      if (typeof userData.fcmToken === "string" && userData.fcmToken.length > 0) {
        target.fcmToken = userData.fcmToken;
      }
    }

    targets.push(target);
  }

  return targets;
}

/**
 * Optional Twilio SMS fallback when TWILIO_ACCOUNT_SID, TWILIO_AUTH_TOKEN,
 * and TWILIO_FROM_NUMBER environment variables are configured.
 */
async function sendSmsFallback(to: string, body: string): Promise<boolean> {
  const sid = process.env.TWILIO_ACCOUNT_SID;
  const token = process.env.TWILIO_AUTH_TOKEN;
  const from = process.env.TWILIO_FROM_NUMBER;

  if (!sid || !token || !from) {
    return false;
  }

  const url = `https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`;
  const auth = Buffer.from(`${sid}:${token}`).toString("base64");
  const params = new URLSearchParams({ To: to, From: from, Body: body });

  const response = await fetch(url, {
    method: "POST",
    headers: {
      Authorization: `Basic ${auth}`,
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: params.toString(),
  });

  if (!response.ok) {
    logger.warn(`Twilio SMS failed for ${to}: ${response.status} ${await response.text()}`);
    return false;
  }
  return true;
}

/**
 * Dispatch FCM push + optional SMS alerts when a new SOS incident is created.
 */
export const onSosIncidentCreated = onDocumentCreated(
  "incidents/{incidentId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const incidentId = event.params.incidentId;
    const data = snap.data();
    const userId = String(data.userId ?? "");
    const userName = String(data.userName ?? "A P.A.C.E. User");
    const address = String(data.address ?? "Location attached");
    const geo = data.initialLocation as admin.firestore.GeoPoint | undefined;
    const lat = geo?.latitude ?? 0;
    const lng = geo?.longitude ?? 0;

    if (!userId) {
      logger.warn(`Incident ${incidentId} missing userId`);
      return;
    }

    const targets = await resolveGuardianTargets(userId);
    const guardianUids = targets
      .map((t) => t.uid)
      .filter((id): id is string => Boolean(id));
    const tokens = targets
      .map((t) => t.fcmToken)
      .filter((t): t is string => Boolean(t));

    // Persist authorized guardian UIDs on the incident for Firestore security rules
    await snap.ref.set(
      {
        guardianUids,
        alertDispatchedAt: admin.firestore.FieldValue.serverTimestamp(),
        notifiedContactsCount: targets.length,
      },
      { merge: true }
    );

    if (tokens.length > 0) {
      const multicastRes = await admin.messaging().sendEachForMulticast({
        tokens,
        notification: {
          title: `🚨 SOS Alert: ${userName}`,
          body: `${userName} triggered an emergency alert near ${address}. Tap to track live.`,
        },
        data: {
          type: "SOS_ALERT",
          incidentId,
          userId,
          userName,
          lat: String(lat),
          lng: String(lng),
        },
        android: {
          priority: "high",
          notification: {
            channelId: "pace_emergency",
            priority: "max",
          },
        },
      });
      logger.info(
        `FCM sent for incident ${incidentId}: ${multicastRes.successCount} ok, ${multicastRes.failureCount} failed`
      );
    }

    const mapsUrl = `https://maps.google.com/?q=${lat},${lng}`;
    const smsBody = `🚨 P.A.C.E. SOS ALERT: ${userName} needs help!\nLocation: ${address}\nMap: ${mapsUrl}`;

    await Promise.all(
      targets.map((t) => sendSmsFallback(t.phone, smsBody))
    );
  }
);

/**
 * Notify guardians when an active SOS incident is resolved or cancelled.
 */
export const onSosIncidentUpdated = onDocumentUpdated(
  "incidents/{incidentId}",
  async (event) => {
    const before = event.data?.before.data();
    const after = event.data?.after.data();
    if (!before || !after) return;

    if (before.status === "ACTIVE" && (after.status === "RESOLVED" || after.status === "CANCELLED")) {
      const incidentId = event.params.incidentId;
      const userId = String(after.userId ?? "");
      const userName = String(after.userName ?? "A P.A.C.E. User");

      if (!userId) return;
      const targets = await resolveGuardianTargets(userId);
      const tokens = targets
        .map((t) => t.fcmToken)
        .filter((t): t is string => Boolean(t));

      if (tokens.length > 0) {
        await admin.messaging().sendEachForMulticast({
          tokens,
          notification: {
            title: `✅ SOS ${after.status}: ${userName}`,
            body: `${userName}'s emergency alert has been marked as ${after.status}.`,
          },
          data: {
            type: "SOS_UPDATE",
            incidentId,
            status: String(after.status),
          },
        });
      }
    }
  }
);
