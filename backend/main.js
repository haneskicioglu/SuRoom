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

const server = http.createServer(async function (req, res) {
    try {
        const directory = req.url.substring(1).split("/");
        let query = directory.pop().split("?");
        directory.push(query.shift());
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
        else if (directory[0] === "version") {
            returnResponse(200, {}, { version: currentVersion });
        }
        else if (directory[0] === "search") {
            const room = await database.searchRooms(query?.building, query?.capacity)
            const thisDate = new Intl.DateTimeFormat("en-CA", {timeZone: "Europe/Istanbul"}).format(new Date());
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
            returnResponse(200, {}, roomIdsWithEvents);
        }
        else if (directory[0] === "room") {
            if (directory.length < 2) returnResponse(400, {}, { e: "Missing building code!" });
            else if (directory.length < 3) returnResponse(400, {}, { e: "Missing room code!" });
            else {
                const room = await database.getRoom(directory[1], directory[2]);
                if (room === null) returnResponse(404, {}, { e: "Room not found!" });
                else {
                    const thisDate = new Intl.DateTimeFormat("en-CA", {timeZone: "Europe/Istanbul"}).format(new Date());
                    const events = await database.searchEvents(directory[1], directory[2], thisDate, thisDate);
                    const roomWithEvent = database.getCurrentEvents([room], events);
                    console.log(roomWithEvent);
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
                const date = (directory.length < 4) ? new Intl.DateTimeFormat("en-CA", {timeZone: "Europe/Istanbul"}).format(new Date()) : directory[3];
                if (!/^\d{4}-\d{2}-\d{2}$/.test(date)) returnResponse(400, {}, { e: "Invalid date format! Please use YYYY-MM-DD." });
                const events = await database.searchEvents(directory[1], directory[2], date, date);
                if (events.length === 0) returnResponse(404, {}, { e: "Schedule not found!" });
                else returnResponse(200, {}, events);
            }
        }
        // else if (directory[0] === "dbtest") {
        //     returnResponse(200, {}, JSON.stringify(await database.getAllRooms(), null, 2));
        // }
        // else if (directory[0] === "allevents") {
        //     returnResponse(200, {}, JSON.stringify(await database.getAllEvents(), null, 2));
        // }
        // else if (directory[0] === "update") {
        //     returnResponse(200, {}, await database.fetchRooms());
        // }
        // else if (directory[0] === "updateevents") {
        //     returnResponse(200, {}, await database.fetchEvents());
        // }
        else if (directory[0] === "searchevents") {
            returnResponse(200, {}, await database.searchEvents(query?.building, query?.room, query?.startDate, query?.endDate, query?.clubEvent));
        }
        // else if (directory[0] === "login") {
        //     returnResponse(200, {}, { e: "Login endpoint" });
        // }
        else if (directory[0] === "register") {
            if (!query?.name) returnResponse(400, {}, { e: "Missing username!" });
            const bool = await database.fetchSUIS("https://suis.sabanciuniv.edu/prod/sis_api.is_student_service.api_get_is_student?p_email="+username+"@sabanciuniv.edu")
            const isStudent = bool?.status === "1";
            returnResponse(200, {}, { exists: isStudent });
        }
        else {
            returnResponse(404, {}, { e: "Endpoint not found" });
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