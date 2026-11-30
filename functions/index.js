/**
 * SheSafe Cloud Functions (needs the Blaze plan; stays within the free quota).
 *
 * notifySos      – when an SOS alert is created, push it to the trusted
 *                  contacts who also use SheSafe.
 * checkLateTrips – every minute, finds trips 5+ minutes past their
 *                  expected arrival, marks them "late" and warns the
 *                  contact and the owner. Runs on the server, so it still
 *                  works if her phone is off or taken.
 */
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { initializeApp } = require('firebase-admin/app');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();
const db = getFirestore();

const REGION = 'europe-west1';
const GRACE_MS = 5 * 60 * 1000;

function projectId() {
  try {
    return JSON.parse(process.env.FIREBASE_CONFIG).projectId;
  } catch (_) {
    return process.env.GCLOUD_PROJECT;
  }
}

function trackingUrl(tripId) {
  return `https://${projectId()}.web.app/?trip=${tripId}`;
}

function mapsLink(geo) {
  return geo ? `https://maps.google.com/?q=${geo.latitude.toFixed(5)},${geo.longitude.toFixed(5)}` : '';
}

/** Push tokens of SheSafe users whose phone number is in `phones`. */
async function tokensForPhones(phones) {
  const tokens = [];
  const clean = [...new Set((phones || []).filter(Boolean))];
  for (let i = 0; i < clean.length; i += 10) {
    const snap = await db.collection('users').where('phone', 'in', clean.slice(i, i + 10)).get();
    snap.forEach((doc) => {
      const token = doc.get('fcmToken');
      if (token) tokens.push(token);
    });
  }
  return tokens;
}

async function push(tokens, title, body, data = {}) {
  if (!tokens.length) return;
  await getMessaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    data,
    android: { priority: 'high' },
  });
}

exports.notifySos = onDocumentCreated({ document: 'alerts/{alertId}', region: REGION }, async (event) => {
  const alert = event.data && event.data.data();
  if (!alert || alert.type !== 'sos') return;
  const link = mapsLink(alert.location);
  const tokens = await tokensForPhones(alert.contactPhones);
  await push(
    tokens,
    `SOS — ${alert.ownerName || 'SheSafe'}`,
    `J'ai besoin d'aide. ${link}`.trim(),
    { type: 'sos', link },
  );
});

exports.checkLateTrips = onSchedule({ schedule: 'every 1 minutes', region: REGION }, async () => {
  const limit = Timestamp.fromMillis(Date.now() - GRACE_MS);
  const snap = await db
    .collection('trips')
    .where('status', '==', 'active')
    .where('expectedArrival', '<=', limit)
    .get();

  for (const doc of snap.docs) {
    const trip = doc.data();
    await doc.ref.update({ status: 'late', lateAt: FieldValue.serverTimestamp() });

    const link = trackingUrl(doc.id);
    const contactTokens = await tokensForPhones([trip.contactPhone]);
    await push(
      contactTokens,
      `${trip.ownerName || 'Votre proche'} n'a pas confirmé son arrivée`,
      `Destination : ${trip.destination}. Appelez-la et suivez son trajet.`,
      { type: 'late', link },
    );

    const owner = await db.collection('users').doc(trip.ownerUid).get();
    const ownerToken = owner.get('fcmToken');
    if (ownerToken) {
      await push([ownerToken], 'Ça va ?', 'Ton contact a été prévenu. Ouvre SheSafe.', { type: 'late' });
    }
  }
});
