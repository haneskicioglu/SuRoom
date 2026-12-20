const path = require('path');
const http = require('http');
const fs = require('fs');
const fetch = require('node-fetch');
const { exec, spawn } = require('child_process');
if (!fs.existsSync("./config.json")) {
    if (!fs.existsSync("../../config.json")) {
        console.log("SUROOM-BACKEND > Config file not found. Please create a config.json file in the root directory.");
        process.exit(1);
    }
    fs.copyFileSync("../../config.json", "./config.json");
}
const config = JSON.parse(fs.readFileSync("./config.json", "utf-8"));
const crypto = require('crypto');
const database = require('./database');
var admin = require("firebase-admin");
const { getAppCheck } = require('firebase-admin/app-check');
admin.initializeApp({ credential: admin.credential.cert(config.firebase) });

const uploadEndpoints = [];
let currentVersion = null;

function execute(command, options = {}) {
    return new Promise((resolve, reject) => {
        exec(command, options, (error, stdout, stderr) => {
            if (error) return reject(error);
            resolve({ stdout, stderr });
        });
    });
}
(async () => {
    currentVersion = (await execute("git rev-parse origin/main", { cwd: path.resolve(__dirname, "../") })).stdout.trim();
})();
function formatTime(date) {
    return new Intl.DateTimeFormat("en-GB", {
        timeZone: "Europe/Istanbul",
        hour: "2-digit",
        minute: "2-digit",
        second: "2-digit",
        hourCycle: "h23"
    }).format(date);
}
function isInside(x, y, poly) {
    let inside = false;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
        const [xi, yi] = poly[i];
        const [xj, yj] = poly[j];
        const hit = (yi > y) !== (yj > y) &&
            x < ((xj - xi) * (y - yi)) / (yj - yi) + xi;
        if (hit) inside = !inside;
    }
    return inside;
}
function distMeters(a, b) {
    const dLat = (b[0] - a[0]) * 111320;
    const dLon = (b[1] - a[1]) * 111320 * Math.cos(((a[0] + b[0]) / 2) * Math.PI / 180);
    return Math.hypot(dLat, dLon);
}
function distToPolygonMeters(lat, lon, poly) {
    if (isInside(lat, lon, poly)) return 0;
    const cosLat = Math.cos(lat * Math.PI / 180);
    let min = Infinity;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
        const ax = (poly[j][1] - lon) * 111320 * cosLat;
        const ay = (poly[j][0] - lat) * 111320;
        const bx = (poly[i][1] - lon) * 111320 * cosLat;
        const by = (poly[i][0] - lat) * 111320;
        const d = distToWall(0, 0, ax, ay, bx, by);
        if (d < min) min = d;
    }
    return min;
}
function distToWall(px, py, ax, ay, bx, by) {
    const dx = bx - ax;
    const dy = by - ay;
    const lenSq = dx * dx + dy * dy;
    let t = lenSq === 0 ? 0 : ((px - ax) * dx + (py - ay) * dy) / lenSq;
    t = Math.max(0, Math.min(1, t));
    return Math.hypot(px - (ax + t * dx), py - (ay + t * dy));
}
function distToRoomMeters(latitude, longitude, roomCorners, widthM, heightM) {
    const [tl, tr, bl, br] = roomCorners;
    const roomWidth = distMeters(tl, tr);
    const roomHeight = distMeters(tl, bl);
    const scaleX = roomWidth / widthM;
    const scaleY = roomHeight / heightM;
    const px = (longitude - tl[1]) * 111320 * Math.cos(((tl[0] + tr[0]) / 2) * Math.PI / 180) / scaleX;
    const py = (latitude - tl[0]) * 111320 / scaleY;
    const ax = 0, ay = 0;
    const bx = distMeters(tl, tr) / scaleX, by = 0;
    return distToWall(px, py, ax, ay, bx, by);
}
const server = http.createServer(async function (req, res) {
    try {
        const directory = req.url.substring(1).split("/");
        let query = directory.pop().split("?");
        directory.push(query.shift());
        for (let i = 0; i < directory.length; i++) directory[i] = decodeURIComponent(directory[i]);
        if (query.length) query = query[0];
        if (query.includes("&")) {
            query = query.split("&").reduce((acc, curr) => {
                const [key, value] = curr.split("=");
                acc[key] = value;
                return acc;
            }, {});
        }
        else {
            query = query.length > 0 ? { [query.split("=")[0]]: query.split("=")[1] } : {};
        }
        if (directory[directory.length - 1].endsWith("?")) directory[directory.length - 1] = directory[directory.length - 1].substring(0, directory[directory.length - 1].length - 1);
        const isUpload = uploadEndpoints[directory.join("/")] && uploadEndpoints[directory.join("/")].includes(req.method);
        if (!isUpload) {
            const sizeHeader = req.headers["content-length"];
            if (sizeHeader && sizeHeader > 1 * 1024 * 1024) {
                res.writeHead(413, { "Content-Type": "application/json" });
                res.end(JSON.stringify({ e: "Request body is too large. Please shorten the JSON or text payload for this request." }));
                return;
            }
        }
        const body = isUpload ? { exists: true, json: false, data: null, err: null, upload: true, raw: req } : await new Promise((resolve, reject) => {
            let t = 0;
            let b = "";
            req.on("data", function (c) {
                b += c;
            });
            req.on("end", function () {
                let r = null;
                if (b == "") {
                    t = 0;
                    b = null;
                }
                else {
                    r = b;
                    try {
                        b = JSON.parse(b);
                        t = 2;
                    } catch (error) {
                        t = 1;
                    }
                }
                resolve({ exists: t !== 0, json: t === 2, data: b, err: null, raw: r });
            });
            req.on("error", function (err) {
                reject(err);
            });
        }).catch(err => ({ exists: false, json: false, data: null, err: err }));
        function returnResponse(statusCode = 200, headers = {}, data) {
            if (!res.headersSent) {
                headers["Content-Type"] = "application/json; charset=utf-8";
                res.writeHead(statusCode, headers);
            }
            if (typeof data === "object") data = JSON.stringify(data);
            res.end(data);
        }
        function returnHeaderOnly(statusCode = 200, headers = {}) {
            res.headersSent = true;
            headers["Content-Type"] = "application/json; charset=utf-8";
            res.writeHead(statusCode, headers);
        }
        async function verifyAppCheck(req) {
            const token = req.headers['x-firebase-appcheck'];
            if (!token) return false;

            try {
                await getAppCheck().verifyToken(token);
                return true;
            } catch {
                return false;
            }
        }
        if (directory[0] === "githubcommited") {
            if (!config.github || !config.github.webhookSecret) returnResponse(500, {}, { e: "GitHub webhook secret not configured. Please set the webhookSecret in config.json." });
            if (req.method === "POST") {
                if (!req.headers["x-hub-signature-256"]) returnResponse(401, {}, { e: "Missing X-Hub-Signature-256 header. Please ensure your GitHub webhook is configured correctly." });
                const expectedSignature = "sha256=" + crypto.createHmac("sha256", config.github.webhookSecret).update(body.raw).digest("hex");
                const sigBuffer = Buffer.from(req.headers["x-hub-signature-256"], "utf8");
                const expectedBuffer = Buffer.from(expectedSignature, "utf8");
                if (sigBuffer.length === expectedBuffer.length && crypto.timingSafeEqual(sigBuffer, expectedBuffer)) {
                    returnResponse(200, {}, { e: "Webhook received." });
                    checkForUpdates();
                }
                else returnResponse(401, {}, { e: "Invalid signature. Please check your GitHub webhook secret." });
            }
            else returnResponse(405, {}, { e: "Method not allowed. Please use POST." });
        }
        else if (directory[0] === ".well-known") {
            if (directory[1] === "assetlinks.json") {
                returnResponse(200, { "Content-Type": "application/json" }, [{
                    "relation": ["delegate_permission/common.handle_all_urls"],
                    "target": {
                        "namespace": "android_app",
                        "package_name": "com.youcantdrop.suroom",
                        "sha256_cert_fingerprints": ["D0:48:4F:01:A8:F4:28:A3:D9:D0:05:A6:A5:7C:86:7F:C8:13:2F:5E:EF:91:89:F6:6D:C1:B9:65:8D:EC:BD:CC"]
                    }
                }]);
            }
            else if (directory[1] === "apple-app-site-association") {
                returnResponse(200, { "Content-Type": "application/json" }, {
                    "applinks": {
                        "apps": [],
                        "details": [{
                            "appID": "787MA6925D.com.youcantdrop.suroom.app",
                            "paths": ["*"]
                        }]
                    }
                });
            }
        }
        else if (directory[0] === "api") {
            directory.shift();
            const user = await (async () => {
                if (!req.headers.authorization) return null;
                try {
                    const decodedToken = await admin.auth().verifyIdToken(req.headers.authorization);
                    return {
                        uid: decodedToken.uid,
                        email: decodedToken.email,
                        emailVerified: decodedToken.email_verified,
                    };
                }
                catch (error) {
                    console.error("SUROOM-BACKEND > Error verifying Firebase ID token:", error);
                    return null;
                }
            })();
            const thisDate = new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date());
            if (directory[0] === "version") {
                returnResponse(200, {}, { version: currentVersion });
            }
            else if (directory[0] === "me") {
                if (!user) return returnResponse(401, {}, { e: "Unauthorized. Please provide a valid Firebase ID token in the Authorization header." });
                const userRecord = await (async () => {
                    let record = await database.getUser(user.email);
                    if (!record) {
                        await database.createUser(user.email);
                        record = await database.getUser(user.email);
                    }
                    return record;
                })();
                if (req.method === "GET") {
                    returnResponse(200, {}, { email: user.email, emailVerified: user.emailVerified, ...userRecord });
                }
                else if (req.method === "PATCH") {
                    if (!body.exists || !body.json) return returnResponse(400, {}, { e: "Invalid request body" });
                    if (body.data.preferredClub === undefined && !body.data.settings && !body.data.name) return returnResponse(400, {}, { e: "Missing fields to update" });
                    if (body.data.preferredClub !== undefined) {
                        if (body.data.preferredClub !== null && !userRecord.clubs.some(c => c.url === body.data.preferredClub)) {
                            return returnResponse(400, {}, { e: "You are not a member of the specified club" });
                        }
                    }
                    if (body.data.name) {
                        if (typeof body.data.name !== "string" || body.data.name.trim().length === 0) return returnResponse(400, {}, { e: "Invalid name" });
                        if (userRecord.clubs.length) return returnResponse(403, {}, { e: "Board members of student clubs are not allowed to change their names" });
                    }
                    if (body.data.settings) {
                        if (typeof body.data.settings !== "object") return returnResponse(400, {}, { e: "Invalid settings" });
                        body.data.settings = { ...userRecord.settings, ...body.data.settings };
                        // settings validation can be added here if needed
                    }
                    const userUpdateResult = await database.updateUser(user.email, body.data);
                    if (!userUpdateResult) return returnResponse(500, {}, { e: "Error updating user" });
                    returnResponse(200, {}, { email: user.email, emailVerified: user.emailVerified, ...userUpdateResult });
                }
                else return returnResponse(405, {}, { e: "Method not allowed" });
            }
            else if (directory[0] === "search") {
                const room = await database.searchRooms(query?.building, query?.capacity)
                const events = await database.searchEvents(query?.building, undefined, thisDate, thisDate);
                const roomIdsWithEvents = database.getCurrentEvents(room, events).map(r => {
                    if (r.currentEvent) {
                        r.currentEvent = {
                            eventName: r.currentEvent.eventName,
                            occupier: r.currentEvent.occupier,
                            isCourse: r.currentEvent.isCourse
                        };
                    }
                    return r;
                });
                const roomIdsWithClaims = await database.getClaimsForRooms(roomIdsWithEvents, user ? user.email : null, query?.building, query?.capacity);
                returnResponse(200, {}, roomIdsWithClaims);
            }
            else if (directory[0] === "room") {
                if (directory.length < 2) returnResponse(400, {}, { e: "Missing building code!" });
                else if (directory.length < 3) returnResponse(400, {}, { e: "Missing room code!" });
                else {
                    const room = await database.getRoom(directory[1], directory[2]);
                    if (room === null) returnResponse(404, {}, { e: "Room not found!" });
                    else {
                        const events = await database.searchEvents(directory[1], directory[2], thisDate, thisDate);
                        const roomWithEvent = database.getCurrentEvents([room], events);
                        const roomWithClaim = await database.getClaim(directory[1], directory[2]);
                        if (roomWithClaim && roomWithEvent[0].availability === "AVAILABLE") {
                            roomWithEvent[0].availability = "CLAIMED";
                            const startRepeat = new Date(thisDate + "T00:00:00+03:00");
                            const endRepeat = new Date(thisDate + "T23:59:59+03:00");
                            const repeatDays = "UMTWRFS"[new Date(thisDate + "T00:00:00+03:00").getDay()];
                            const endTime = roomWithClaim.until ? formatTime(roomWithClaim.until) : "23:59:59";
                            roomWithEvent[0].currentEvent = {
                                "id": "CLAIM",
                                "building": directory[1],
                                "roomcode": directory[2],
                                "isCourse": 0,
                                "isRepeat": 0,
                                "startRepeat": startRepeat,
                                "endRepeat": endRepeat,
                                "repeatDays": repeatDays,
                                "startTime": formatTime(roomWithClaim.start),
                                "endTime": endTime,
                                "courseInfo": null,
                                "eventName": roomWithClaim.reason,
                                "occupier": (user && user.email === roomWithClaim.user) ? "you" : "someone",
                                "additionalInfo": null,
                                "club": null,
                                "clubEvent": 0,
                                "currentlyHappening": true,
                                "until": endTime.substring(0, 5)
                            }
                            events.push(roomWithEvent[0].currentEvent);
                            events.sort((a, b) => {
                                const aStart = new Date(thisDate + "T" + a.startTime + ":00+03:00");
                                const bStart = new Date(thisDate + "T" + b.startTime + ":00+03:00");
                                return aStart - bStart;
                            });
                        }
                        if (roomWithEvent.length === 0) returnResponse(404, {}, { e: "Schedule not found!" });
                        else {
                            const roomData = roomWithEvent[0];
                            roomData.schedule = events;
                            returnResponse(200, {}, roomData);
                        }

                    }
                }
            }
            else if (directory[0] === "schedule") {
                if (directory.length < 2) returnResponse(400, {}, { e: "Missing building code!" });
                else if (directory.length < 3) returnResponse(400, {}, { e: "Missing room code!" });
                else {
                    const date = (directory.length < 4) ? new Intl.DateTimeFormat("en-CA", { timeZone: "Europe/Istanbul" }).format(new Date()) : directory[3];
                    if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) returnResponse(400, {}, { e: "Invalid date format! Please use YYYY-MM-DD." });
                    const events = await database.searchEvents(directory[1], directory[2], date, date);
                    if (thisDate === date) {
                        await database.getClaim(directory[1], directory[2]).then(claim => {
                            if (claim) {
                                const startRepeat = new Date(date + "T00:00:00+03:00");
                                const endRepeat = new Date(date + "T23:59:59+03:00");
                                const repeatDays = "UMTWRFS"[new Date(date + "T00:00:00+03:00").getDay()];
                                const endTime = claim.until ? formatTime(claim.until) : "23:59:59";
                                events.push({
                                    "id": "CLAIM",
                                    "building": directory[1],
                                    "roomcode": directory[2],
                                    "isCourse": 0,
                                    "isRepeat": 0,
                                    "startRepeat": startRepeat,
                                    "endRepeat": endRepeat,
                                    "repeatDays": repeatDays,
                                    "startTime": formatTime(claim.start),
                                    "endTime": endTime,
                                    "courseInfo": null,
                                    "eventName": claim.reason,
                                    "occupier": (user && user.email === claim.user) ? "you" : "someone",
                                    "additionalInfo": null,
                                    "club": null,
                                    "clubEvent": 0,
                                    "currentlyHappening": true,
                                    "until": endTime.substring(0, 5)
                                });
                                events.sort((a, b) => {
                                    const aStart = new Date(date + "T" + a.startTime + ":00+03:00");
                                    const bStart = new Date(date + "T" + b.startTime + ":00+03:00");
                                    return aStart - bStart;
                                });
                            }
                        });
                    }
                    returnResponse(200, {}, events);
                }
            }
            else if (directory[0] === "searchevents") {
                returnResponse(200, {}, await database.searchEvents(query?.building, query?.room, query?.startDate, query?.endDate, query?.clubEvent));
            }
            else if (directory[0] === "buildings") {
                returnResponse(200, {}, await database.getBuildings());
            }
            else if (directory[0] === "register") {
                if (req.method !== "POST") return returnResponse(405, {}, { e: "Method not allowed" });
                if (!body.exists || !body.json) return returnResponse(400, {}, { e: "Invalid request body" });
                const { email, password } = body.data;
                if (!email || !password) return returnResponse(400, {}, { e: "Missing email or password" });
                const bool = await database.fetchSUIS("prod/sis_api.is_student_service.api_get_is_student?p_email=" + encodeURIComponent(email.trim()));
                const isStudent = bool?.status === 1;
                if (!isStudent) return returnResponse(403, {}, { e: "Only Sabancı University students can register" });
                try {
                    const userRecord = await admin.auth().createUser({
                        email: email,
                        password: password,
                    });
                    return returnResponse(200, {}, { uid: userRecord.uid });
                } catch (error) {
                    if (error.code === 'auth/email-already-exists') {
                        return returnResponse(409, {}, { e: "Email already exists" });
                    }
                    else if (error.code === 'auth/invalid-email') {
                        return returnResponse(400, {}, { e: "Invalid email format" });
                    }
                    else if (error.code === 'auth/operation-not-allowed') {
                        return returnResponse(500, {}, { e: "Operation not allowed. Please check your Firebase configuration." });
                    }
                    else if (error.code === 'auth/too-many-requests') {
                        return returnResponse(429, {}, { e: "Too many requests. Please try again later." });
                    }
                    else if (error.code === 'auth/internal-error') {
                        if (error.message && error.message.includes("PASSWORD_DOES_NOT_MEET_REQUIREMENTS")) {
                            return returnResponse(400, {}, { e: `Your password is missing these requirements:\n${error.message.match(/Missing password requirements:\s*\[([^\]]+)\]/i)[1].split(/,\s*/).map(requirement => requirement.trim()).filter(Boolean).map(r => `· ${r}`).join("\n")}` });
                        }
                        return returnResponse(500, {}, { e: "Internal error: " + error.message });
                    }
                    else {
                        console.error("Error creating new user:", error);
                        return returnResponse(500, {}, { e: "Error creating new user" });
                    }
                }
            }
            else if (directory[0] === "claimroom") {
                if (!user) return returnResponse(401, {}, { e: "Unauthorized. Please provide a valid Firebase ID token in the Authorization header." });
                const userRecord = await database.getUser(user.email);
                if (!userRecord) return returnResponse(404, {}, { e: "User not found in the database. Please use /api/me first!" });
                if (!user.emailVerified) return returnResponse(403, {}, { e: "Email not verified. Please verify your email before claiming a room." });
                if (req.method === "POST") {
                    if (userRecord.claim !== null) return returnResponse(403, {}, { e: "You have already claimed a room. Please release the room before claiming another." });
                    if (!body.exists || !body.json) return returnResponse(400, {}, { e: "Invalid request body" });
                    const room = await database.getRoom(body.data.building, body.data.room);
                    if (!room) return returnResponse(404, {}, { e: "Room not found" });
                    const events = await database.searchEvents(body.data.building, body.data.room, thisDate, thisDate);
                    const roomWithEvent = database.getCurrentEvents([room], events);
                    if (roomWithEvent.length === 0) return returnResponse(404, {}, { e: "Schedule not found" });
                    const currentEvent = roomWithEvent[0].currentEvent;
                    if (currentEvent) return returnResponse(403, {}, { e: "Room is currently occupied by an event" });
                    if (!body.data.size || typeof body.data.size !== "number" || body.data.size <= 0) return returnResponse(400, {}, { e: "Missing or invalid size for claiming the room" });
                    if (body.data.size > room.capacity) return returnResponse(400, {}, { e: "Requested size exceeds room capacity" });
                    const nextEvent = roomWithEvent[0].until ? new Date(thisDate + "T" + roomWithEvent[0].until + ":00+03:00") : null;
                    if (body.data.until) {
                        if (!/^\d{2}:\d{2}$/.test(body.data.until)) return returnResponse(400, {}, { e: "Invalid time format. Please use HH:MM." });
                        const untilTime = new Date(thisDate + "T" + body.data.until + ":00+03:00");
                        if (isNaN(untilTime.getTime())) return returnResponse(400, {}, { e: "Invalid time format. Please use HH:MM." });
                        if (nextEvent && untilTime > nextEvent) return returnResponse(400, {}, { e: "You can only claim the room until the next event starts." });
                        const now = new Date();
                        if (untilTime <= now) return returnResponse(400, {}, { e: "The 'until' time must be in the future." });
                        body.data.until = untilTime;
                    }
                    else if (body.data.until === null && nextEvent) {
                        body.data.until = nextEvent;
                    }
                    if (!body.data.reason || typeof body.data.reason !== "string" || body.data.reason.trim().length === 0 || !["Generic", "Study", "Club meeting", "Event", "Other"].includes(body.data.reason.trim())) return returnResponse(400, {}, { e: "Missing or invalid reason for claiming the room" });
                    if (body.data.description && (typeof body.data.description !== "string" || body.data.description.trim().length > 280)) return returnResponse(400, {}, { e: "Invalid description for claiming the room" });
                    body.data.description = body.data.reason.trim() + ((!body.data.description || body.data.description.trim() === "") ? "" : " - " + body.data.description.trim());
                    try {
                        const claimResult = await database.claimRoom(user.email, body.data.building, body.data.room, body.data.description, body.data.until);
                        if (!claimResult) return returnResponse(500, {}, { e: "Error claiming room" });
                        return returnResponse(200, {}, { e: "Room claimed successfully" });
                    }
                    catch (error) {
                        console.error("SUROOM-BACKEND > Error claiming room:", error);
                        return returnResponse(500, {}, { e: "Error claiming room" });
                    }
                }
                else if (req.method === "DELETE") {
                    if (userRecord.claim === null) return returnResponse(403, {}, { e: "You have not claimed any room." });
                    try {
                        await database.releaseRoom(user.email);
                        return returnResponse(200, {}, { e: "Room released successfully" });
                    }
                    catch (error) {
                        console.error("SUROOM-BACKEND > Error releasing room:", error);
                        return returnResponse(500, {}, { e: "Error releasing room" });
                    }
                }
                else return returnResponse(405, {}, { e: "Method not allowed" });

            }
            else if (directory[0] === "whereami") {
                console.log("/whereami requested")
                const CAMPUS_BOUNDARY = [
                    [40.894062, 29.371622],
                    [40.888770, 29.375150],
                    [40.888322, 29.379190],
                    [40.888352, 29.381173],
                    [40.893631, 29.386170],
                    [40.898980, 29.380924],
                    [40.895656, 29.374215],
                ];
                if (req.method !== "POST") return returnResponse(405, {}, { e: "Method not allowed" });
                if (!body.exists || !body.json) return returnResponse(400, {}, { e: "Invalid request body" });
                if (body.data.latitude === undefined || body.data.longitude === undefined || body.data.accuracy === undefined || body.data.altitude === undefined) return returnResponse(400, {}, { e: "Missing latitude or longitude" });
                if (typeof body.data.latitude !== "number" || typeof body.data.longitude !== "number" || body.data.latitude < -90 || body.data.latitude > 90 || body.data.longitude < -180 || body.data.longitude > 180) return returnResponse(400, {}, { e: "Invalid latitude or longitude" });
                if (typeof body.data.accuracy !== "number" || body.data.accuracy < 0) return returnResponse(400, {}, { e: "Invalid accuracy" });
                if (typeof body.data.altitude !== "number") return returnResponse(400, {}, { e: "Invalid altitude" });
                const appCheckValid = await verifyAppCheck(req);
                if (!appCheckValid) {
                    console.log("App Check verification failed for /whereami request");
                    return returnResponse(403, {}, { e: "App security check failed" });
                }
                const userRecord = user ? await database.getUser(user.email) : null;
                const userClaim = userRecord?.claim ?? null;
                const now = new Date();
                let activeClaim = null;
                if (userClaim) {
                    const expiresAt = userClaim.until ? new Date(userClaim.until) : new Date(thisDate + "T23:59:59+03:00");
                    activeClaim = {
                        building: userClaim.building,
                        room: userClaim.room,
                        expiresAt: expiresAt.toISOString(),
                        lastConfirmed: userClaim.lastConfirmed ? new Date(userClaim.lastConfirmed).toISOString() : null,
                    };
                }
                const isInsideCampus = isInside(body.data.latitude, body.data.longitude, CAMPUS_BOUNDARY);
                if (!isInsideCampus) return returnResponse(200, {}, { e: "You are outside the campus boundary", inCampus: false, claim: activeClaim, possibleBuildings: [], possibleRooms: [] });
                const { latitude: lat, longitude: lon, accuracy } = body.data;
                const bufferMeters = Math.min(Math.max(accuracy || 10, 15), 30);
                const buildings = await database.getBuildings();
                const possibleBuildings = [];
                const possibleRooms = [];
                for (const building of buildings) {
                    const c = building.location?.corners;
                    if (!c || c.length !== 4) continue;
                    const poly = [c[0], c[1], c[3], c[2]];
                    if (distToPolygonMeters(lat, lon, poly) <= bufferMeters) possibleBuildings.push(building);
                }
                if (possibleBuildings.length === 0) {
                    return returnResponse(200, {}, { e: "You are inside the campus boundary but not inside any building", inCampus: true, claim: activeClaim, possibleBuildings: possibleBuildings, possibleRooms: possibleRooms });
                }
                const roomsOfPossibleBuildings = await database.getRoomsOfBuildings(possibleBuildings.map(b => b.building));
                for (const room of roomsOfPossibleBuildings) {
                    if (!room.corners?.length) continue;
                    if (distToPolygonMeters(lat, lon, room.corners) <= bufferMeters) {
                        possibleRooms.push(room);
                    }
                }
                return returnResponse(200, {}, { e: "You might be inside these locations: "+ possibleRooms.map(r => r.building + " " + r.room).join(", "), inCampus: true, claim: activeClaim, possibleBuildings: possibleBuildings.map(r => r.building), possibleRooms: possibleRooms.map(r => r.building + " " + r.room) });
            }
            else {
                return returnResponse(404, {}, { e: "Endpoint not found" });
            }
        }
        else {
            return returnResponse(404, {}, { e: "Endpoint not found" });
        }
    }
    catch (error) {
        console.error("SUROOM-BACKEND > Error handling request:", error);
        res.writeHead(500, { "Content-Type": "application/json" });
        res.end(JSON.stringify({ e: "Internal server error", details: error.message }));
    }
})
function delay(ms) {
    return new Promise(resolve => setTimeout(resolve, ms));
}
server.listen(config.port, function (error) {
    if (error) {
        console.log("SUROOM-BACKEND > Something went wrong", error);
    }
    else {
        console.log("SUROOM-BACKEND > Listening on " + config.port);
    }
})
async function checkForUpdates() {
    await execute("git switch main", { cwd: path.resolve(__dirname, "../") });
    await execute("git fetch origin", { cwd: path.resolve(__dirname, "../") });
    const newCommitHash = (await execute("git rev-parse origin/main", { cwd: path.resolve(__dirname, "../") })).stdout.trim();
    if (newCommitHash === currentVersion) {
        console.log("SUROOM-BACKEND > No new commits detected.");
        return;
    }
    const { stdout } = await execute("git diff --name-only HEAD..origin/main -- backend/", { cwd: path.resolve(__dirname, "../") });
    const backendChanges = stdout.trim().split("\n").map(s => s.substring(9)).map(s => s.trim()).filter(s => s.length > 0);
    if (backendChanges.length > 0) {
        console.log("SUROOM-BACKEND > Backend changes detected. Restarting server...");
        await execute("git reset --hard origin/main", { cwd: path.resolve(__dirname, "../") });
        restartServer();
    }
    else {
        console.log("SUROOM-BACKEND > No backend changes detected.");
        currentVersion = newCommitHash;
    }
}
function restartServer() {
    console.log("SUROOM-BACKEND > Restarting server...");
    server.close(() => {
        console.log("SUROOM-BACKEND > Server closed. Restarting...");
        spawn("node", ["."], { cwd: __dirname, detached: true, stdio: "ignore" }).unref();
        process.exit(0);
    });
}