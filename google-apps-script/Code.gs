/**
 * Mostafa's Math Hub — Auto Google Calendar Event + Google Meet Link Creator
 *
 * Setup:
 * 1. Open https://script.google.com -> New project -> paste this file.
 * 2. Left sidebar: Services (+) -> add "Google Calendar API" (Identifier: Calendar).
 * 3. Replace WEBHOOK_SECRET below with your own random secret string.
 * 4. Deploy -> New deployment -> Web app:
 *    - Execute as: Me
 *    - Who has access: Anyone
 * 5. Copy the Web app URL + WEBHOOK_SECRET into admin.html -> "الجدول والمواعيد".
 */

const WEBHOOK_SECRET = "CHANGE_ME_TO_A_LONG_RANDOM_SECRET";
const TIMEZONE = "Africa/Cairo";

function doPost(e) {
  try {
    const body = JSON.parse(e.postData.contents || "{}");
    if (!WEBHOOK_SECRET || body.secret !== WEBHOOK_SECRET) {
      return jsonOut({ ok: false, error: "Unauthorized" });
    }

    const title = body.title || "Math Lesson — Mostafa's Math Hub";
    const description = body.description || "";
    const startTime = body.start_time; // ISO string
    const endTime = body.end_time;     // ISO string
    const attendees = [];
    if (body.student_email) {
      attendees.push({ email: body.student_email });
    }

    const eventResource = {
      summary: title,
      description: description,
      start: { dateTime: startTime, timeZone: TIMEZONE },
      end: { dateTime: endTime, timeZone: TIMEZONE },
      attendees: attendees,
      conferenceData: {
        createRequest: {
          requestId: "mh-" + new Date().getTime() + "-" + Math.floor(Math.random() * 10000),
          conferenceSolutionKey: { type: "hangoutsMeet" }
        }
      }
    };

    const created = Calendar.Events.insert(eventResource, "primary", {
      conferenceDataVersion: 1,
      sendUpdates: attendees.length ? "all" : "none"
    });

    const meetLink =
      created.hangoutLink ||
      ((created.conferenceData && created.conferenceData.entryPoints)
        ? (created.conferenceData.entryPoints.find(p => p.entryPointType === "video") || {}).uri
        : "") ||
      "";

    return jsonOut({
      ok: true,
      event_id: created.id || "",
      meet_link: meetLink
    });
  } catch (err) {
    return jsonOut({ ok: false, error: String(err) });
  }
}

function jsonOut(obj) {
  return ContentService
    .createTextOutput(JSON.stringify(obj))
    .setMimeType(ContentService.MimeType.JSON);
}
