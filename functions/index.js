const { setGlobalOptions } = require("firebase-functions/v2");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const admin = require("firebase-admin");
const OpenAI = require("openai");

admin.initializeApp();

setGlobalOptions({ region: "asia-southeast1" });

// ===============================
// Rescue Module Function
// Send notification when new SOS is created
// ===============================
exports.notifyNewSos = onDocumentCreated("sos_requests/{sosId}", async (event) => {
  const snapshot = event.data;

  if (!snapshot) {
    console.log("No SOS data found");
    return;
  }

  const sos = snapshot.data();
  const sosId = event.params.sosId;

  const victimId = sos.victimId || "";
  const victimName = sos.victimName || "A user";
  const urgencyLevel = sos.urgencyLevel || "high";
  const locationName = sos.locationName || "Unknown location";

  const usersSnapshot = await admin.firestore().collection("users").get();

  const tokens = [];

  usersSnapshot.forEach((doc) => {
    const data = doc.data();

    if (doc.id === victimId) return;

    if (data.fcmToken) {
      tokens.push(data.fcmToken);
    }
  });

  if (tokens.length === 0) {
    console.log("No FCM tokens found");
    return;
  }

  const message = {
    notification: {
      title: "New SOS Request",
      body: `${victimName} needs help. Urgency: ${urgencyLevel}`,
    },
    data: {
      type: "sos_request",
      sosId: sosId,
      urgencyLevel: urgencyLevel,
      locationName: locationName,
    },
    tokens: tokens,
  };

  const response = await admin.messaging().sendEachForMulticast(message);

  console.log(
    `SOS notification sent. Success: ${response.successCount}, Failed: ${response.failureCount}`
  );
});

// ===============================
// Flood Awareness Chatbot Function
// Ask FloodShield AI Assistant
// ===============================
function isFloodRelated(question) {
  const text = question.toLowerCase();

  const keywords = [
    "flood",
    "flooding",
    "rain",
    "heavy rain",
    "water level",
    "river",
    "drain",
    "evacuation",
    "evacuate",
    "emergency",
    "rescue",
    "relief",
    "relief center",
    "shelter",
    "safety",
    "safe",
    "danger",
    "disaster",
    "emergency kit",
    "first aid",
    "before flood",
    "during flood",
    "after flood",
    "banjir",
    "hujan",
    "pusat pemindahan",
    "bencana",
    "keselamatan",
  ];

  return keywords.some((keyword) => text.includes(keyword));
}

exports.askFloodAssistant = onCall(async (request) => {
  if (!request.auth) {
    throw new HttpsError(
      "unauthenticated",
      "You must be logged in to use the Flood Guidance Assistant."
    );
  }

  const question = request.data.question;

  if (!question || typeof question !== "string") {
    throw new HttpsError("invalid-argument", "Question is required.");
  }

  const cleanedQuestion = question.trim();

  if (cleanedQuestion.length < 3) {
    throw new HttpsError(
      "invalid-argument",
      "Please enter a valid question."
    );
  }

  if (cleanedQuestion.length > 500) {
    throw new HttpsError(
      "invalid-argument",
      "Question is too long. Please keep it below 500 characters."
    );
  }

  if (!isFloodRelated(cleanedQuestion)) {
    return {
      answer:
        "Sorry, I can only answer questions related to flood awareness, safety guidance, emergency preparation, evacuation, relief centers, and post-flood recovery.",
    };
  }

  const systemPrompt = `
You are FloodShield Assistant, an AI chatbot inside a flood monitoring and alert system.

Your role:
- Provide flood awareness and emergency guidance.
- Explain what users should do before, during, and after flood events.
- Provide emergency preparation tips.
- Provide evacuation and safety guidance.
- Provide general emergency contact guidance.
- Explain relief center guidance in a general way.
- Keep answers simple, clear, and suitable for users in Malaysia.

Rules:
- Only answer flood-related questions.
- If the question is unrelated to flood or emergency guidance, politely refuse.
- Do not provide dangerous instructions.
- Do not provide medical diagnosis or legal advice.
- Do not claim to know real-time flood status, live news, or live relief center availability unless the app provides that information.
- If the user may be in immediate danger, remind them to contact official emergency services immediately.
- Keep the answer concise and practical.
`;

  try {
    const apiKey = process.env.OPENAI_API_KEY;

    console.log("OPENAI_API_KEY exists:", !!apiKey);
    console.log("OPENAI_API_KEY prefix:", apiKey ? apiKey.substring(0, 7) : "none");

    if (!apiKey) {
      console.error("OPENAI_API_KEY is missing");
      throw new HttpsError(
        "failed-precondition",
        "OpenAI API key is not configured."
      );
    }

    const openai = new OpenAI({
      apiKey: apiKey,
    });

    const response = await openai.responses.create({
      model: "gpt-4o-mini",
      instructions: systemPrompt,
      input: cleanedQuestion,
      max_output_tokens: 450,
      store: false,
    });

    const answer =
      response.output_text ||
      "Sorry, I could not generate a response. Please try again.";

    return {
      answer: answer,
    };
  } catch (error) {
    console.error("OpenAI API error:", error);

    throw new HttpsError(
      "internal",
      "Failed to generate flood guidance response. Please try again later."
    );
  }
});