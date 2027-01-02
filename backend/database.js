const mysql = require('mysql2');
const fs = require('fs');
const path = require('path');
const fetch = require('node-fetch');
const configPath = path.join(__dirname, './config.json');
const config = JSON.parse(fs.readFileSync(configPath, 'utf-8'));
const cheerio = require('cheerio');

let pool;
try {
  pool = mysql.createPool({
    host: "localhost",
    port: config.mysql.dbport,
    user: config.mysql.user,
    password: config.mysql.password,
    database: config.mysql.database,
    multipleStatements: true
  });
  console.log('Connected to MySQL database.');
} catch (error) {
  console.error('Database connection failed:', error.message);
  process.exit(1);
}
function formatTime(date) {
  return new Intl.DateTimeFormat("en-GB", {
    timeZone: "Europe/Istanbul",
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hourCycle: "h23"
  }).format(date);
}
async function fetchSUIS(endpoint) {
  const response = await fetch(`https://suis.sabanciuniv.edu/${endpoint}`, {
    method: "GET",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Basic ${Buffer.from(`${config.suis.user}:${config.suis.pass}`).toString("base64")}`
    }
  });
  const bytes = Buffer.from(await response.arrayBuffer());
  const text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  // API returns invalid JSON for some fields, so we need to repair it before parsing
  try {
    return JSON.parse(text);
  } catch (parseError) {
    const repaired = text.replace(
      /("contact_name"\s*:\s*)(?!")([\s\S]*?)(?=\s*,\s*"[^"]+"\s*:|\s*[}\]])/g,
      (_, prefix, rawValue) => {
        const value = rawValue.trim();
        if (!value) throw parseError;
        return `${prefix}${value === "null" ? "null" : JSON.stringify(value)}`;
      }
    );

    if (repaired === text) throw parseError;
    return JSON.parse(repaired);
  }
}
module.exports.fetchSUIS = fetchSUIS;
async function validateURL(url) {
  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 10000);
  try {
    let res = await fetch(url, {
      method: "HEAD",
      redirect: "follow",
      signal: controller.signal
    });
    if (res.status === 405) {
      res = await fetch(url, {
        method: "GET",
        redirect: "follow",
        signal: controller.signal
      });
    }
    res.body?.destroy?.();
    return res.ok ? url : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}
async function fetchRooms() {
  try {
    const rooms = await fetchSUIS("prod/sis_api.room_service.api_get_rooms");
    if (rooms.status == "0" || !Array.isArray(rooms)) throw new Error("Failed to fetch rooms from SUIS API");
    if (rooms.length === 0) throw new Error("No rooms found in SUIS API response");
    const [hardcodedRooms] = await pool.promise().execute('SELECT * FROM hardcodedRoom');
    const [hardcodedBuildings] = await pool.promise().execute('SELECT * FROM hardcodedBuilding');
    const uniqueBuildings = new Set();

    for (const room of rooms) {
      if (!uniqueBuildings.has(room.building_code)) {
        const hardcodedBuilding = hardcodedBuildings.find(hb => hb.id === room.building_code);
        if (hardcodedBuilding) {
          room.building_desc = hardcodedBuilding.name;
        }
        uniqueBuildings.add(room.building_code);
      }
      if ((room.room_desc.includes("Lab") && room.building_code != "SL") || room.room_desc.includes("Studio")) {
        if (!room.attributes) room.attributes = [];
        room.attributes.push("Locked");
      }
    }
    const concurrency = 20;
    const results = [];
    let index = 0;

    async function tourWorker() {
      while (index < rooms.length) {
        const room = rooms[index++];
        const url = `https://w6.sabanciuniv.edu/fens/virtual-tours/${room.building_code.toLowerCase()}/${room.room_code}`;
        room.tourURL = await validateURL(url);
      }
    }

    await Promise.all(
      Array.from({ length: Math.min(concurrency, rooms.length) }, tourWorker)
    );


    const [buildingRows] = await pool.promise().execute('SELECT building, name FROM building');
    const buildingsToAdd = [];
    const buildingsToRemove = [];
    const budldingsToUpdate = [];
    for (const building of uniqueBuildings) {
      const dbBuilding = buildingRows.find(b => b.building === building);
      if (!dbBuilding) {
        buildingsToAdd.push({ building, name: rooms.find(r => r.building_code === building).building_desc || null });
      } else {
        if (dbBuilding.name !== (rooms.find(r => r.building_code === building).building_desc || null)) {
          budldingsToUpdate.push({ building, name: rooms.find(r => r.building_code === building).building_desc || null });
        }
      }
    }
    for (const dbBuilding of buildingRows) {
      const existsInAPI = uniqueBuildings.has(dbBuilding.building);
      if (!existsInAPI && !hardcodedBuildings.some(hb => hb.id === dbBuilding.building)) {
        buildingsToRemove.push(dbBuilding);
      }
    }
    for (const room of rooms) {
      const hardcodedRoom = hardcodedRooms.find(hr => hr.building === room.building_code && hr.code === room.room_code);
      if (hardcodedRoom) {
        if (hardcodedRoom.description) room.room_desc = hardcodedRoom.description;
        if (hardcodedRoom.aliases) room.aliases = hardcodedRoom.aliases;
        if (hardcodedRoom.attributes) room.attributes = hardcodedRoom.attributes.split(',').map(attr => attr.trim());
      }
    }
    const [roomRows] = await pool.promise().execute('SELECT building, code FROM room');
    const toAdd = [];
    const toRemove = [];
    const alreadyExisting = [];
    for (const room of rooms) {
      const key = `${room.building_code}|${room.room_code}`;
      const existsInDB = roomRows.some(r => r.building === room.building_code && r.code === room.room_code);
      if (!existsInDB) {
        toAdd.push(key);
      } else {
        alreadyExisting.push(key);
      }
    }
    for (const dbRoom of roomRows) {
      const key = `${dbRoom.building}|${dbRoom.code}`;
      const existsInAPI = rooms.some(r => r.building_code === dbRoom.building && r.room_code === dbRoom.code);
      if (!existsInAPI && !hardcodedRooms.some(hr => hr.building === dbRoom.building && hr.code === dbRoom.code)) {
        toRemove.push(key);
      }
    }
    const [roomDetails] = await pool.promise().execute('SELECT * FROM room');
    const toUpdate = [];
    for (const room of roomDetails) {
      const remote = rooms.find(r => r.building_code === room.building && r.room_code === room.code);
      if (remote) {
        const localAttributes = room.attributes ? room.attributes.split(',').map(attr => attr.trim()) : [];
        const remoteAttributes = remote.attributes || [];
        if (room.description !== remote.room_desc || room.category !== remote.category || room.capacity !== remote.capacity || room.efficiency !== remote.efficiency || JSON.stringify(localAttributes.sort()) !== JSON.stringify(remoteAttributes.sort()) || (room.tourURL ?? null) !== (remote.tourURL ?? null)) {
          toUpdate.push(`${room.building}|${room.code}`);
        }
      }
    }
    const connection = await pool.promise().getConnection();
    try {
      await connection.beginTransaction();
      if (buildingsToAdd.length > 0) {
        const addValues = buildingsToAdd.map(building => [building.building, building.name]);
        await connection.execute('INSERT INTO building (building, name) VALUES ' + addValues.map(() => '(?, ?)').join(', '), addValues.flat());
      }
      if (budldingsToUpdate.length > 0) {
        for (const building of budldingsToUpdate) {
          await connection.execute('UPDATE building SET name = ? WHERE building = ?', [building.name, building.building]);
        }
      }
      if (toAdd.length > 0) {
        const addValues = toAdd.map(key => {
          const [building, code] = key.split('|');
          const room = rooms.find(
            r => String(r.building_code) === building && String(r.room_code) === code
          );
          if (!room) throw new Error(`Could not find API room for ${key}`);
          return [
            room.building_code, room.room_code, room.room_desc ?? null,
            room.category ?? null, room.capacity ?? null, room.efficiency ?? null,
            room.attributes ? room.attributes.join(',') : null,
            room.aliases ? (Array.isArray(room.aliases) ? room.aliases.join(',') : room.aliases) : null,
            room.tourURL ?? null
          ];
        });
        await connection.execute('INSERT INTO room (building, code, description, category, capacity, efficiency, attributes, aliases, tourURL) VALUES ' + addValues.map(() => '(?, ?, ?, ?, ?, ?, ?, ?, ?)').join(', '), addValues.flat());
      }
      if (toRemove.length > 0) {
        const removeValues = toRemove.map(key => {
          const [building, code] = key.split('|');
          return [building, code];
        });
        await connection.execute('DELETE FROM room WHERE ' + removeValues.map(() => '(building = ? AND code = ?)').join(' OR '), removeValues.flat());
      }
      if (toUpdate.length > 0) {
        for (const key of toUpdate) {
          const [building, code] = key.split('|');
          const room = rooms.find(r => r.building_code === building && r.room_code === code);
          const local = roomDetails.find(r => r.building === building && r.code === code);
          if (!room || !local) {
            continue;
          }
          const updatedFields = [];
          const updatedValues = [];
          if (room.room_desc !== local.description) {
            updatedFields.push('description = ?');
            updatedValues.push(room.room_desc);
          }
          if (room.category !== local.category) {
            updatedFields.push('category = ?');
            updatedValues.push(room.category);
          }
          if (room.capacity !== local.capacity) {
            updatedFields.push('capacity = ?');
            updatedValues.push(room.capacity);
          }
          if (room.efficiency !== local.efficiency) {
            updatedFields.push('efficiency = ?');
            updatedValues.push(room.efficiency);
          }
          if (room.attributes && room.attributes.sort().join(',') !== local.attributes.split(',').sort().join(',')) {
            updatedFields.push('attributes = ?');
            updatedValues.push(room.attributes.join(','));
          }
          if (room.aliases && room.aliases.split(",").sort().join(',') !== local.aliases.split(',').sort().join(',')) {
            updatedFields.push('aliases = ?');
            updatedValues.push(room.aliases);
          }
          if ((room.tourURL ?? null) !== (local.tourURL ?? null)) {
            updatedFields.push('tourURL = ?');
            updatedValues.push(room.tourURL ?? null);
          }
          if (updatedFields.length > 0) {
            await connection.execute(`UPDATE room SET ${updatedFields.join(', ')} WHERE building = ? AND code = ?`, [...updatedValues, building, code]);
          }
        }
      }
      if (buildingsToRemove.length > 0) {
        const removeValues = buildingsToRemove.map(building => building.building);
        await connection.execute('DELETE FROM building WHERE ' + removeValues.map(() => 'building = ?').join(' OR '), removeValues);
      }
      await connection.execute("INSERT INTO lastUpdated (updateName, lastUpdate) VALUES ('roomDetails', CURRENT_TIMESTAMP) ON DUPLICATE KEY UPDATE lastUpdate = CURRENT_TIMESTAMP;");
      await connection.commit();
      return { s: true, buildingsAdded: buildingsToAdd.length, buildingsRemoved: buildingsToRemove.length, buildingsUpdated: budldingsToUpdate.length, roomsAdded: toAdd.length, roomsRemoved: toRemove.length, roomsUpdated: toUpdate.length };
    }
    catch (error) {
      await connection.rollback();
      throw error;
    }
    finally {
      await connection.release();
    }
  }
  catch (error) {
    console.error('Error fetching rooms from database:', error.message);
    return { s: false, e: error.message, details: error.stack };
  }
}
module.exports.fetchRooms = fetchRooms;
async function findOccupierMembers(occupier, membersByName) {
  function normalizeName(name) {
    return name
      .normalize('NFD')
      .replace(/\p{M}/gu, '')
      .toLowerCase()
      .replace(/[^\p{L}\p{N}]+/gu, ' ')
      .trim()
      .split(/\s+/)
      .filter(Boolean);
  }
  const occupierWords = new Set(normalizeName(occupier));
  if (occupierWords.size === 0) return [];
  return Object.entries(membersByName)
    .filter(([fullName]) => {
      const memberWords = new Set(normalizeName(fullName));
      return [...occupierWords].every(word => memberWords.has(word));
    })
    .map(([name, member]) => ({ name, ...member }));
}
async function getMembers() {
  const clubBoardMembers = await (async () => {
    const [rows] = await pool.promise().execute('SELECT u.name AS name, u.preferredClub AS defaultClub, m.email, c.name AS club, c.url, c.code FROM club_memberships m, clubs c, user u WHERE m.club = c.url AND m.email = u.email ORDER BY u.name ASC;');
    const clubBoardMembers = {};
    for (const row of rows) {
      if (!clubBoardMembers[row.name]) {
        clubBoardMembers[row.name] = {
          email: row.email,
          defaultClub: row.defaultClub,
          clubs: []
        };
      }
      clubBoardMembers[row.name].clubs.push({ name: row.club, url: row.url, code: row.code });
    }
    return clubBoardMembers;
  })();
  return clubBoardMembers;
}
exports.getMembers = getMembers;
exports.find = findOccupierMembers;
async function fetchEvents() {
  try {
    const normalizeDate = value => String(value).slice(0, 10);
    const normalizeTime = value => {
      const [h, m, s = "00"] = String(value).trim().split(":");
      return `${h.padStart(2, "0")}:${m.padStart(2, "0")}:${s.slice(0, 2).padStart(2, "0")}`;
    };
    const makeKey = ({ id, building, roomcode, startRepeat, startTime, repeatDays }) => `${id}|${building}|${roomcode}|${normalizeDate(startRepeat)}|${normalizeTime(startTime)}|${repeatDays}`;
    const [rooms] = await pool.promise().execute('SELECT building, code FROM room');
    const [existingEvents] = await pool.promise().execute("SELECT id, building, roomcode, DATE_FORMAT(startRepeat, '%Y-%m-%d') AS startRepeat, TIME_FORMAT(startTime, '%H:%i:%s') AS startTime, repeatDays FROM event;");
    const remainingExisting = new Set(existingEvents.map(makeKey));
    const seenApiKeys = new Set();
    const eventsToAdd = [];
    const clubMembers = await getMembers();
    for (const room of rooms) {
      const events = await fetchSUIS("prod/sis_api.room_schedule_service.api_get_room_schedule?p_building_code=" + room.building + "&p_room_code=" + room.code);
      if (events.status == "0" || !Array.isArray(events)) {
        console.error(`Failed to fetch events for room ${room.building} ${room.code} from SUIS API`);
        continue;
      };
      console.log(`Fetched ${events.length} events for room ${room.building} ${room.code}`);
      for (const event of events) {
        const key = makeKey({
          id: event.crn,
          building: room.building,
          roomcode: room.code,
          startRepeat: event.start_date,
          startTime: event.begin_time,
          repeatDays: event.day_code
        });
        if (seenApiKeys.has(key)) continue;
        seenApiKeys.add(key);
        if (remainingExisting.delete(key)) continue;
        if (event.contact_name === null) {
          let instructors = event.instructors || [];
          const primaryInstructor = instructors.find(instructor => instructor.primary === "Y");
          if (primaryInstructor) {
            event.contact_name = primaryInstructor.name;
          }
          else if (instructors.length > 0) {
            event.contact_name = instructors[0].name;
          }
          else {
            event.contact_name = "Unknown";
          }
        }
        let clubCode = null;
        let clubEstimated = false;
        if (event.contact_name !== "Unknown") {
          if (event.type !== "course") {
            const members = await findOccupierMembers(event.contact_name, clubMembers);
            if (members.length == 1) {
              const member = members[0];
              if (member.clubs.length > 1) {
                if (member.defaultClub) {
                  clubCode = member.defaultClub;
                  clubEstimated = true;
                }
                else {
                  clubEstimated = true;
                  console.log(`MULTIPLECLUBS > ${member.name} (${member.email}) is a member of (${member.clubs.map(c => c.name).join(", ")}) and is the occupier of event ${event.crn} (${event.event_name})`);
                }
              }
              else if (member.clubs.length === 1) {
                clubCode = member.clubs[0].url;
                clubEstimated = true;
              }
            }
          }
        }
        const eventObj = {
          id: event.crn,
          building: room.building,
          roomcode: room.code,
          isCourse: event.type === "course",
          isRepeat: event.start_date !== event.end_date,
          startRepeat: event.start_date,
          endRepeat: event.end_date,
          repeatDays: event.day_code,
          startTime: event.begin_time + ":00",
          endTime: event.end_time + ":00",
          courseInfo: event.type === "course" ? JSON.stringify({
            course: event.course_code,
            title: event.course_title,
            instructors: event.instructors
          }) : null,
          eventName: event.type === "course" ? event.course_code + " - " + event.course_title : event.event_name,
          occupier: event.contact_name,
          additionalInfo: null,
          clubCode,
          clubEstimated
        };
        eventsToAdd.push(eventObj);
      }
    }
    const eventsToRemove = [...remainingExisting].map(key => {
      const [id, building, roomcode, startRepeat, startTime] = key.split("|");
      return { id, building, roomcode, startRepeat, startTime };
    });
    const connection = await pool.promise().getConnection();
    try {
      await connection.beginTransaction();
      if (eventsToAdd.length > 0) {
        const adds = [];
        let addValues = [];
        eventsToAdd.forEach(event => {
          addValues.push([
            event.id, event.building, event.roomcode, event.isCourse, event.isRepeat,
            event.startRepeat, event.endRepeat, event.repeatDays, event.startTime,
            event.endTime, event.courseInfo, event.eventName, event.occupier,
            event.additionalInfo, event.clubCode, event.clubEstimated
          ]);
          if (addValues.length === 500) {
            adds.push(addValues);
            addValues = [];
          }
        });
        if (addValues.length > 0) {
          adds.push(addValues);
        }
        for (const av of adds) {
          const result = await connection.execute('INSERT INTO event (id, building, roomcode, isCourse, isRepeat, startRepeat, endRepeat, repeatDays, startTime, endTime, courseInfo, eventName, occupier, additionalInfo, clubCode, clubEstimated) VALUES ' + av.map(() => '(?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)').join(', '), av.flat());
          if (result[0].affectedRows !== av.length) {
            console.error(`Expected to add ${av.length} events, but only added ${result[0].affectedRows}`);
          }
          else {
            console.log(`Added ${result[0].affectedRows} events`);
          }
        }
      }
      if (eventsToRemove.length > 0) {
        const removes = [];
        let removeValues = [];
        eventsToRemove.forEach(event => {
          removeValues.push([event.id, event.building, event.roomcode, event.startRepeat, event.startTime]);
          if (removeValues.length === 500) {
            removes.push(removeValues);
            removeValues = [];
          }
        });
        if (removeValues.length > 0) {
          removes.push(removeValues);
        }
        for (const rv of removes) {
          const result = await connection.execute('DELETE FROM event WHERE ' + rv.map(() => '(id = ? AND building = ? AND roomcode = ? AND startRepeat = ? AND startTime = ?)').join(' OR '), rv.flat());
          if (result[0].affectedRows !== rv.length) {
            console.error(`Expected to remove ${rv.length} events, but only removed ${result[0].affectedRows}`);
          }
          else {
            console.log(`Removed ${result[0].affectedRows} events`);
          }
        }
      }
      await connection.commit();
      console.log("Done!");
      await connection.execute("INSERT INTO lastUpdated (updateName, lastUpdate) VALUES ('events', CURRENT_TIMESTAMP) ON DUPLICATE KEY UPDATE lastUpdate = CURRENT_TIMESTAMP;");
      return { s: true, eventsAdded: eventsToAdd.length, eventsRemoved: eventsToRemove.length };
    }
    catch (error) {
      await connection.rollback();
      throw error;
    }
    finally {
      await connection.release();
    }
  }
  catch (error) {
    console.error('Error fetching events from database:', error.message);
    return { s: false, e: error.message, details: error.stack };
  }
}
module.exports.fetchEvents = fetchEvents;
async function fetchClubs() {
  try {
    const clubsText = await fetch("https://studentlife.sabanciuniv.edu/en/clubs").then(res => res.text()).catch(err => console.error(err));
    const $ = cheerio.load(clubsText);
    const clubs = [];
    const [overrides] = await pool.promise().execute('SELECT * FROM hardcodedClub');
    const overrideMap = {};
    for (const row of overrides) {
      overrideMap[row.url] = {};
      if (row.code) overrideMap[row.url].code = row.code;
      if (row.url) overrideMap[row.url].url = row.url;
      if (row.logoURL) overrideMap[row.url].icon = row.logoURL;
      if (row.name) overrideMap[row.url].name = row.name;
      if (row.hideCode) overrideMap[row.url].hideCode = row.hideCode;
    }
    $('.clubs').find('.person-item').each((i, el) => {
      const clubName = $(el).find('.primary').text().trim();
      const clubURL = $(el).find(".primary").eq(0).find('a').attr('href').trim();
      const clubAmblem = "https://studentlife.sabanciuniv.edu" + $(el).find('img').attr('src');
      const code = (clubName.includes("(") && clubName.includes(")")) ? clubName.split("(")[1].split(")")[0] : null;
      const rawName = (code) ? clubName.split("(")[0].trim() : clubName;
      const clubData = {
        name: rawName,
        code: code,
        url: clubURL,
        icon: clubAmblem,
        hideCode: 0
      };
      if (overrideMap[clubURL]) {
        if (overrideMap[clubURL].name) clubData.name = overrideMap[clubURL].name;
        if (overrideMap[clubURL].code) clubData.code = overrideMap[clubURL].code;
        if (overrideMap[clubURL].icon) clubData.icon = overrideMap[clubURL].icon;
        if (overrideMap[clubURL].url) clubData.url = overrideMap[clubURL].url;
        if (overrideMap[clubURL].hideCode) clubData.hideCode = overrideMap[clubURL].hideCode;
      }
      clubs.push(clubData);
    });
    const [existingClubs] = await pool.promise().execute('SELECT * FROM clubs');
    const existingUrls = new Set(existingClubs.map(club => club.url));
    const newClubs = clubs.filter(club => !existingUrls.has(club.url));
    const connection = await pool.promise().getConnection();
    try {
      await connection.beginTransaction();
      if (newClubs.length > 0) {
        const addValues = newClubs.map(club => [club.code, club.url, club.name, club.icon, club.hideCode ?? false]);
        await connection.execute('INSERT INTO clubs (code, url, name, logoURL, hideCode) VALUES ' + addValues.map(() => '(?, ?, ?, ?, ?)').join(', '), addValues.flat());
      }
      const toBeUpdatedClubs = clubs.filter(club => existingUrls.has(club.url));
      let updatedCount = 0;
      for (const club of toBeUpdatedClubs) {
        const existingClub = existingClubs.find(c => c.url === club.url);
        if (!existingClub) continue;
        const updates = [];
        const updateValues = [];
        if (club.code !== existingClub.code) {
          updates.push('code = ?');
          updateValues.push(club.code);
        }
        if (club.name !== existingClub.name) {
          updates.push('name = ?');
          updateValues.push(club.name);
        }
        if (club.icon !== existingClub.logoURL) {
          updates.push('logoURL = ?');
          updateValues.push(club.icon);
        }
        if (club.hideCode !== existingClub.hideCode || (club.hideCode === undefined && existingClub.hideCode !== false)) {
          updates.push('hideCode = ?');
          updateValues.push(club.hideCode ?? false);
        }
        if (updates.length > 0) {
          updatedCount++;
          await connection.execute(`UPDATE clubs SET ${updates.join(', ')} WHERE url = ?`, [...updateValues, club.url]);
        }
      }
      const toBeRemovedClubs = existingClubs.filter(club => !clubs.some(c => c.url === club.url));
      if (toBeRemovedClubs.length > 0) {
        const removeValues = toBeRemovedClubs.map(club => club.url);
        await connection.execute('DELETE FROM clubs WHERE ' + removeValues.map(() => 'url = ?').join(' OR '), removeValues);
      }
      await connection.commit();
      await connection.execute("INSERT INTO lastUpdated (updateName, lastUpdate) VALUES ('clubs', CURRENT_TIMESTAMP) ON DUPLICATE KEY UPDATE lastUpdate = CURRENT_TIMESTAMP;");
      return { s: true, clubsAdded: newClubs.length, clubsUpdated: updatedCount, clubsRemoved: toBeRemovedClubs.length };
    }
    catch (error) {
      await connection.rollback();
      console.error('Error updating clubs in database:', error.message);
      return { s: false, e: error.message, details: error.stack };
    }
    finally {
      await connection.release();
    }
  }
  catch (error) {
    console.error('Error fetching clubs:', error.message);
    return { s: false, e: error.message, details: error.stack };
  }
}
module.exports.fetchClubs = fetchClubs;
async function fetchClubMembers() {
  try {
    const clubMembers = {};
    const [clubs] = await pool.promise().execute('SELECT url FROM clubs');
    for (const club of clubs) {
      const clubHTML = await fetch(`https://studentlife.sabanciuniv.edu/${club.url}`).then(res => res.text()).catch(err => console.error(err));
      const $ = cheerio.load(clubHTML);
      const members = [];

      $('table > tbody').find("tr").each(async (i, el) => {
        function fixName(n) {
          const parts = n.split(" ");
          for (let i = 0; i < parts.length; i++) {
            if (parts[i].length > 0) {
              parts[i] = parts[i][0].toUpperCase() + parts[i].slice(1).toLowerCase();
            }
          }
          return parts.join(" ");
        }
        const name = $(el).find("td").eq(0).text().trim();
        const email = $(el).find("td").eq(1).text().trim();
        const position = $(el).find("td").eq(2).text().trim();
        if (email && email.includes("@")) members.push({ name: fixName(name), email, position });
      });
      if (members.length > 0) {
        clubMembers[club.url] = members;
      }
      else {
        clubMembers[club.url] = [];
      }
    }
    const [users] = await pool.promise().execute('SELECT email FROM user');
    let usersToInsert = [];
    for (const clubUrl in clubMembers) {
      for (const member of clubMembers[clubUrl]) {
        const userExists = users.some(u => u.email === member.email);
        const alreadyInserted = usersToInsert.some(u => u[0] === member.email);
        if (!userExists && !alreadyInserted) {
          usersToInsert.push([member.email, member.name]);
        }
      }
    }
    let membershipsToInsert = [];
    let membershipsToDelete = [];
    for (const clubUrl in clubMembers) {
      const [existingMemberships] = await pool.promise().execute('SELECT email, club FROM club_memberships WHERE club = ?', [clubUrl]);
      for (const existingMember of existingMemberships) {
        const isStillAMember = clubMembers[clubUrl].some(m => m.email === existingMember.email);
        if (!isStillAMember) {
          membershipsToDelete.push([clubUrl, existingMember.email]);
        }
      }
      for (const member of clubMembers[clubUrl]) {
        const isAlreadyAMember = existingMemberships.some(m => m.email === member.email && m.club === clubUrl);
        if (!isAlreadyAMember) {
          membershipsToInsert.push([clubUrl, member.email]);
        }
      }
    }
    const connection = await pool.promise().getConnection();
    try {
      const usersAdded = usersToInsert.length;
      await connection.beginTransaction();
      while (usersToInsert.length > 0) {
        const insertions = usersToInsert.length > 500 ? usersToInsert.splice(0, 500) : usersToInsert;
        usersToInsert = usersToInsert.length > 500 ? usersToInsert.splice(500) : [];
        await connection.execute('INSERT INTO user (email, name) VALUES ' + insertions.map(() => '(?, ?)').join(', '), insertions.flat());
      }
      const membershipsAdded = membershipsToInsert.length;
      console.log(`Adding ${membershipsAdded} memberships and removing ${membershipsToDelete.length} memberships`);
      while (membershipsToInsert.length > 0) {
        const insertions = membershipsToInsert.length > 500 ? membershipsToInsert.splice(0, 500) : membershipsToInsert;
        membershipsToInsert = membershipsToInsert.length > 500 ? membershipsToInsert.splice(500) : [];
        await connection.execute('INSERT INTO club_memberships (club, email) VALUES ' + insertions.map(() => '(?, ?)').join(', '), insertions.flat());
      }
      const membershipsRemoved = membershipsToDelete.length;
      while (membershipsToDelete.length > 0) {
        const deletions = membershipsToDelete.length > 500 ? membershipsToDelete.splice(0, 500) : membershipsToDelete;
        membershipsToDelete = membershipsToDelete.length > 500 ? membershipsToDelete.splice(500) : [];
        await connection.execute('DELETE FROM club_memberships WHERE ' + deletions.map(() => '(club = ? AND email = ?)').join(' OR '), deletions.flat());
      }
      await connection.commit();
      await connection.execute("INSERT INTO lastUpdated (updateName, lastUpdate) VALUES ('clubMembers', CURRENT_TIMESTAMP) ON DUPLICATE KEY UPDATE lastUpdate = CURRENT_TIMESTAMP;");
      return { s: true, usersAdded, membershipsAdded, membershipsRemoved };
    }
    catch (error) {
      try {
        await connection.rollback();
      } catch (rollbackError) {
        console.error('Rollback failed:', rollbackError.message);
      }
      console.error('Original database error:', error);
      return { s: false, e: error.message, details: error.stack };
    }
    finally {
      await connection.release();
    }
  }
  catch (error) {
    console.error('Error fetching club members:', error.message);
    return { s: false, e: error.message, details: error.stack };
  }
}
module.exports.fetchClubMembers = fetchClubMembers;
async function searchEvents(building, roomcode, startDate, endDate, isClubEvent = false) {
  const conditions = [];
  const params = [];
  if (building && building.trim() !== "") {
    conditions.push('building = ?');
    params.push(building);
  }
  if (roomcode && roomcode.trim() !== "") {
    conditions.push('roomcode = ?');
    params.push(roomcode);
  }
  if (startDate && startDate.trim() !== "") {
    conditions.push('startRepeat <= ?');
    params.push(startDate);
  }
  if (endDate && endDate.trim() !== "") {
    conditions.push('endRepeat >= ?');
    params.push(endDate);
  }
  const dayCodes = ['U', 'M', 'T', 'W', 'R', 'F', 'S'];
  if (startDate && endDate) {
    const start = new Date(startDate);
    const end = new Date(endDate);
    const daysInRange = new Set();
    for (let d = new Date(start); d <= end; d.setDate(d.getDate() + 1)) {
      const dayCode = dayCodes[d.getDay()];
      daysInRange.add(dayCode);
    }
    if (daysInRange.size > 0) {
      const dayConditions = Array.from(daysInRange).map(() => 'FIND_IN_SET(?, repeatDays) > 0').join(' OR ');
      conditions.push(`(event.isRepeat = 0 OR (${dayConditions}))`);
      params.push(...daysInRange);
    }
  }
  if (isClubEvent) {
    conditions.push('clubCode IS NOT NULL');
  }
  const [rows] = await pool.promise().execute(
    `SELECT event.*, clubs.name AS club_name, clubs.code AS club_short, clubs.logoURL AS club_logo, clubs.hideCode AS club_hideCode FROM event LEFT JOIN clubs ON event.clubCode = clubs.url ${conditions.length > 0 ? 'WHERE' : ''} ${conditions.join(' AND ')}`,
    params
  );
  return rows.map(r => {
    if (typeof r.courseInfo === "string") {
      try {
        r.courseInfo = JSON.parse(r.courseInfo);
      } catch (error) {
        r.courseInfo = null;
      }
    }
    if (r.isCourse && r.courseInfo && r.courseInfo.instructors && Array.isArray(r.courseInfo.instructors)) {
      r.courseInfo.instructors = r.courseInfo.instructors.map(i => i.name);
    }
    if (r.clubCode) {
      r.club = {
        name: r.club_name || null,
        code: r.club_hideCode ? null : r.club_short || null,
        logoURL: r.club_logo || null
      }
    }
    else if (r.clubEstimated) {
      r.club = {
        name: "Unknown Club",
        code: null,
        logoURL: null
      }
    }
    else {
      r.club = null;
    }
    delete r.clubCode;
    delete r.club_hideCode;
    delete r.club_logo;
    delete r.club_name;
    delete r.club_short;
    r.clubEvent = r.clubEstimated ? 1 : 0;
    delete r.clubEstimated;
    return r;
  });
}
module.exports.searchEvents = searchEvents;
async function searchRooms(building, capacity) {
  const conditions = [];
  const params = [];
  if (building && building.trim() !== "") {
    conditions.push('r.building = ?');
    params.push(building);
  }
  if (capacity && !isNaN(capacity)) {
    conditions.push('r.capacity >= ?');
    params.push(capacity);
  }
  const query = `SELECT r.*, b.location AS building_location FROM room AS r, building AS b WHERE r.building = b.building` + (conditions.length > 0 ? ' AND ' + conditions.join(' AND ') : '');
  const [rows] = await pool.promise().execute(query, params);
  return rows.map(r => {
    if (typeof r.attributes === "string") {
      const attributes = r.attributes.trim();
      r.attributes = attributes ? attributes.split(",").map(f => f.trim()) : [];
    } else if (r.attributes == null) {
      r.attributes = [];
    }
    if (r.attributes.includes("Internet DataPort (Student)")) {
      r.attributes.push("Power Outlets");
    }
    if (r.location && r.building_location) {
      r.location = JSON.parse(r.location);
      r.building_location = JSON.parse(r.building_location);
      r.floors = r.location.floors;
      r.levels = r.location.floors.map(f => f + r.building_location.level);
      const [tl, tr, bl, br] = r.building_location.corners;
      r.corners = r.location.uv.map(([u, v]) => {
        const topLat = tl[0] + u * (tr[0] - tl[0]);
        const botLat = bl[0] + u * (br[0] - bl[0]);
        const lat = topLat + v * (botLat - topLat);
        const topLon = tl[1] + u * (tr[1] - tl[1]);
        const botLon = bl[1] + u * (br[1] - bl[1]);
        const lon = topLon + v * (botLon - topLon);
        return [lat, lon];
      });
      r.uv = r.location.uv;
      r.building_corners = r.building_location.corners;
      r.building_floors = r.building_location.floors;
    }
    delete r.location;
    delete r.building_location;
    return r;
  });
}
module.exports.searchRooms = searchRooms;
async function getRoomsOfBuildings(buildings) {
  try {
    const placeholders = buildings.map(() => '?').join(',');
    const [rows] = await pool.promise().execute(`SELECT r.building, r.code, r.location, b.location AS building_location FROM room AS r, building AS b WHERE r.building = b.building AND r.building IN (${placeholders})`, buildings);
    return rows.map(r => {
      if (r.location && r.building_location) {
        r.location = JSON.parse(r.location);
        r.building_location = JSON.parse(r.building_location);
        r.floors = r.location.floors;
        r.levels = r.location.floors.map(f => f + r.building_location.level);
        const [tl, tr, bl, br] = r.building_location.corners;
        r.corners = r.location.uv.map(([u, v]) => {
          const topLat = tl[0] + u * (tr[0] - tl[0]);
          const botLat = bl[0] + u * (br[0] - bl[0]);
          const lat = topLat + v * (botLat - topLat);
          const topLon = tl[1] + u * (tr[1] - tl[1]);
          const botLon = bl[1] + u * (br[1] - bl[1]);
          const lon = topLon + v * (botLon - topLon);
          return [lat, lon];
        });
      }
      delete r.location;
      delete r.building_location;
      return r;
    });
  }
  catch (error) {
    console.error("DATABASE > Error fetching rooms of buildings:", error);
    throw error;
  }
}
module.exports.getRoomsOfBuildings = getRoomsOfBuildings;
async function getRoom(building, code) {
  try {
    const [rows] = await pool.promise().execute('SELECT r.*, b.location AS building_location FROM room AS r, building AS b WHERE r.building = b.building AND r.building = ? AND r.code = ?', [building, code]);
    if (rows.length === 0) {
      return null;
    }
    const room = rows[0];
    if (typeof room.attributes === "string") {
      const attributes = room.attributes.trim();
      room.attributes = attributes ? attributes.split(",").map(f => f.trim()) : [];
    } else if (room.attributes == null) {
      room.attributes = [];
    }
    if (room.attributes.includes("Internet DataPort (Student)")) {
      room.attributes.push("Power Outlets");
    }
    if (room.location && room.building_location) {
      room.location = JSON.parse(room.location);
      room.building_location = JSON.parse(room.building_location);
      room.floors = room.location.floors;
      room.levels = room.location.floors.map(f => f + room.building_location.level);
      const [tl, tr, bl, br] = room.building_location.corners;
      room.corners = room.location.uv.map(([u, v]) => {
        const topLat = tl[0] + u * (tr[0] - tl[0]);
        const botLat = bl[0] + u * (br[0] - bl[0]);
        const lat = topLat + v * (botLat - topLat);
        const topLon = tl[1] + u * (tr[1] - tl[1]);
        const botLon = bl[1] + u * (br[1] - bl[1]);
        const lon = topLon + v * (botLon - topLon);
        return [lat, lon];
      });
      room.uv = room.location.uv;
      room.building_corners = room.building_location.corners;
      room.building_floors = room.building_location.floors;
    }
    delete room.location;
    delete room.building_location;
    return room;
  }
  catch (error) {
    console.error("DATABASE > Error fetching room:", error);
    throw error;
  }
}
module.exports.getRoom = getRoom;
async function getBuildings() {
  try {
    const [rows] = await pool.promise().execute('SELECT * FROM building');
    return rows.map(r => {
      if (r.location) {
        r.location = JSON.parse(r.location);
      }
      return r;
    });
  }
  catch (error) {
    console.error("DATABASE > Error fetching buildings:", error);
    throw error;
  }
}
module.exports.getBuildings = getBuildings;
function getCurrentEvents(rooms, events) {
  const today = new Date();
  const dayCode = ['U', 'M', 'T', 'W', 'R', 'F', 'S'][today.getDay()];

  for (const event of events) {
    const startDate = new Date(event.startRepeat);
    const endDate = new Date(event.endRepeat);

    startDate.setHours(0, 0, 0, 0);
    endDate.setHours(23, 59, 59, 999);
    const occursToday = !event.isRepeat || (typeof event.repeatDays === 'string' && event.repeatDays.includes(dayCode));
    if (today >= startDate && today <= endDate && occursToday) {
      const startTimeParts = event.startTime.split(':').map(Number);
      const endTimeParts = event.endTime.split(':').map(Number);
      const startTime = new Date(today.getFullYear(), today.getMonth(), today.getDate(), startTimeParts[0], startTimeParts[1], startTimeParts[2]);
      const endTime = new Date(today.getFullYear(), today.getMonth(), today.getDate(), endTimeParts[0], endTimeParts[1], endTimeParts[2]);
      if (today >= startTime && today <= endTime) {
        event.currentlyHappening = true;
        event.until = event.endTime.slice(0, 5);
      }
      else {
        event.currentlyHappening = false;
        if (today < startTime) {
          event.until = event.startTime.slice(0, 5);
        } else {
          event.until = null;
        }
      }
    }
  }
  for (const event of events) {
    if (event.currentlyHappening === undefined) {
      event.currentlyHappening = false;
      event.until = null;
    }
  }
  for (const room of rooms) {
    const roomEvents = events.filter(event =>
      event.building === room.building && event.roomcode === room.code
    );
    const activeEvents = roomEvents.filter(event => event.currentlyHappening);
    const relevantEvents = activeEvents.length ? activeEvents : roomEvents.filter(event => event.until);

    room.availability = activeEvents.length ? "RESERVED" : "AVAILABLE";
    room.currentEvent = activeEvents.reduce(
      (soonestEnding, event) =>
        !soonestEnding || event.endTime < soonestEnding.endTime ? event : soonestEnding,
      null
    );
    room.until = relevantEvents.reduce(
      (earliest, event) => !earliest || event.until < earliest ? event.until : earliest,
      null
    );
  }
  return rooms;
}
module.exports.getCurrentEvents = getCurrentEvents;
async function getUser(email) {
  try {
    const [rows] = await pool.promise().execute('SELECT * FROM user WHERE email = ?', [email]);
    if (rows.length === 0) {
      return null;
    }
    const [clubs] = await pool.promise().execute('SELECT c.name, c.url, c.code FROM club_memberships m JOIN clubs c ON m.club = c.url WHERE m.email = ?', [email]);
    const [claims] = await pool.promise().execute('SELECT *, reason AS description FROM claim WHERE user = ?', [email]);
    rows[0].claim = null;
    if (claims.length > 0) {
      rows[0].claim = {
        building: claims[0].building,
        room: claims[0].room,
        reason: claims[0].reason,
        until: claims[0].until,
        start: claims[0].start,
        lastConfirmed: claims[0].lastConfirmed
      };
    }
    if (clubs.length === 0) {
      rows[0].clubs = [];
    }
    else {
      rows[0].clubs = clubs.map(club => ({
        name: club.name,
        url: club.url,
        code: club.code
      }));
    }
    if (rows[0].settings) {
      try {
        rows[0].settings = JSON.parse(rows[0].settings);
      }
      catch (error) {
        console.error("DATABASE > Error parsing user settings:", error);
        rows[0].settings = {};
      }
    }
    else {
      rows[0].settings = {};
    }
    return rows[0];
  }
  catch (error) {
    console.error("DATABASE > Error fetching user:", error);
    throw error;
  }
}
module.exports.getUser = getUser;
async function createUser(email) {
  try {
    const namepart = email.split("@")[0].replaceAll(".", " ").replaceAll("_", " ").split(" ").map(part => part.charAt(0).toUpperCase() + part.slice(1)).join(" ");
    const [result] = await pool.promise().execute('INSERT INTO user (email, name) VALUES (?, ?)', [email, namepart]);
    if (result.affectedRows === 0) {
      throw new Error(`Failed to create user with email: ${email}`);
    }
    return true;
  }
  catch (error) {
    console.error("DATABASE > Error creating user:", error);
    return false;
  }
}
module.exports.createUser = createUser;
async function updateUser(email, data) {
  try {
    if (data.settings) {
      data.settings = JSON.stringify(data.settings);
    }
    const connection = await pool.promise().getConnection();
    try {
      await connection.beginTransaction();
      if (data.settings) {
        const [settingsResult] = await connection.execute('UPDATE user SET settings = ? WHERE email = ?', [data.settings, email]);
        if (settingsResult.affectedRows === 0) {
          throw new Error(`Failed to update settings`);
        }
      }
      if (data.preferredClub !== undefined) {
        const [clubResult] = await connection.execute('UPDATE user SET preferredClub = ? WHERE email = ?', [data.preferredClub, email]);
        if (clubResult.affectedRows === 0) {
          throw new Error(`Failed to update preferred club`);
        }
      }
      if (data.name) {
        const [nameResult] = await connection.execute('UPDATE user SET name = ? WHERE email = ?', [data.name, email]);
        if (nameResult.affectedRows === 0) {
          throw new Error(`Failed to update name`);
        }
      }
      const [newRow] = await connection.execute('SELECT * FROM user WHERE email = ?', [email]);
      if (newRow.length === 0) {
        throw new Error(`Failed to fetch updated user`);
      }
      await connection.commit();
      return newRow[0];
    }
    catch (error) {
      await connection.rollback();
      throw error;
    }
    finally {
      await connection.release();
    }
  }
  catch (error) {
    console.error("DATABASE > Error updating user:", error);
    return false;
  }
}
module.exports.updateUser = updateUser;
async function deleteUser(userRecord) {
  try {
    const [user] = await pool.promise().execute('SELECT * FROM user WHERE email = ?', [userRecord.email]);
    if (user.length === 0) {
      throw new Error(`User with email ${userRecord.email} does not exist`);
    }
    const connection = await pool.promise().getConnection();
    try {
      await connection.beginTransaction();
      if (userRecord.claim) {
        const [claimResult] = await connection.execute('DELETE FROM claim WHERE user = ?', [userRecord.email]);
        if (claimResult.affectedRows === 0) {
          throw new Error(`Failed to delete claim for user ${userRecord.email}`);
        }
      }
      await connection.execute('DELETE FROM fcm WHERE email = ?', [userRecord.email]);
      await connection.execute('DELETE FROM fcmlive WHERE email = ?', [userRecord.email]);
      if (userRecord.clubs && userRecord.clubs.length > 0) {
        const [settingsResult] = await connection.execute('UPDATE user SET settings = ? WHERE email = ?', [null, userRecord.email]);
        if (settingsResult.affectedRows === 0) {
          throw new Error(`Failed to reset settings for user ${userRecord.email}`);
        }
      }
      else {
        const [deleteResult] = await connection.execute('DELETE FROM user WHERE email = ?', [userRecord.email]);
        if (deleteResult.affectedRows === 0) {
          throw new Error(`Failed to delete user ${userRecord.email}`);
        }
      }
      await connection.commit();
      return true;
    }
    catch (error) {
      await connection.rollback();
      throw error;
    }
    finally {
      await connection.release();
    }
  }
  catch (error) {
    console.error("DATABASE > Error deleting user:", error);
    return false;
  }
}
module.exports.deleteUser = deleteUser;
async function saveFCM(email, token, platform = null) {
  await pool.promise().execute(
    `INSERT INTO fcm (token, email, platform)
     VALUES (?, ?, ?)
     ON DUPLICATE KEY UPDATE email = VALUES(email), platform = VALUES(platform), updatedAt = CURRENT_TIMESTAMP`,
    [token, email, platform]
  );
}
module.exports.saveFCM = saveFCM;
async function findFCM(email) {
  if (!email) return [];
  const [rows] = await pool.promise().execute(
    'SELECT token, platform FROM fcm WHERE email = ? ORDER BY updatedAt DESC',
    [email]
  );
  return rows;
}
module.exports.findFCM = findFCM;
async function deleteFCM(token) {
  await pool.promise().execute('DELETE FROM fcm WHERE token = ?', [token]);
}
module.exports.deleteFCM = deleteFCM;
async function saveLiveToken(email, token, type, activityId = null) {
  await pool.promise().execute(
    `INSERT INTO fcmlive (token, email, type, activityId)
     VALUES (?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE email = VALUES(email), type = VALUES(type), activityId = VALUES(activityId), updatedAt = CURRENT_TIMESTAMP`,
    [token, email, type, activityId]
  );
}
module.exports.saveLiveToken = saveLiveToken;
async function findLiveTokens(email, type) {
  if (!email) return [];
  const [rows] = await pool.promise().execute(
    'SELECT token FROM fcmlive WHERE email = ? AND type = ? ORDER BY updatedAt DESC',
    [email, type]
  );
  return rows.map(r => r.token);
}
module.exports.findLiveTokens = findLiveTokens;
async function deleteLiveTokenByActivity(email, activityId, type = null) {
  if (type) {
    await pool.promise().execute(
      'DELETE FROM fcmlive WHERE email = ? AND activityId = ? AND type = ?',
      [email, activityId, type]
    );
  } else {
    await pool.promise().execute(
      'DELETE FROM fcmlive WHERE email = ? AND activityId = ?',
      [email, activityId]
    );
  }
}
module.exports.deleteLiveTokenByActivity = deleteLiveTokenByActivity;
async function deleteLiveToken(token) {
  await pool.promise().execute('DELETE FROM fcmlive WHERE token = ?', [token]);
}
module.exports.deleteLiveToken = deleteLiveToken;
async function claimRoom(user, building, room, reason, until) {
  try {
    const rightNow = new Date();
    const [result] = await pool.promise().execute('INSERT INTO claim (user, building, room, reason, until, start, lastConfirmed) VALUES (?, ?, ?, ?, ?, ?, ?)', [user, building, room, reason, until, rightNow, rightNow]);
    if (result.affectedRows === 0) {
      throw new Error(`Failed to claim room ${building} ${room} for user ${user}`);
    }
    return true;
  }
  catch (error) {
    console.error("DATABASE > Error claiming room:", error);
    throw error;
  }
}
module.exports.claimRoom = claimRoom;
async function getClaim(building, room) {
  try {
    const [rows] = await pool.promise().execute('SELECT * FROM claim WHERE building = ? AND room = ?', [building, room]);
    if (rows.length === 0) {
      return null;
    }
    return rows[0];
  }
  catch (error) {
    console.error("DATABASE > Error fetching claim:", error);
    throw error;
  }
}
module.exports.getClaim = getClaim;
async function getAllClaims() {
  try {
    const [rows] = await pool.promise().execute('SELECT * FROM claim');
    return rows;
  }
  catch (error) {
    console.error("DATABASE > Error fetching claim:", error);
    throw error;
  }
}
module.exports.getAllClaims = getAllClaims;
async function getClaimsForRooms(rooms, user, building, capacity) {
  try {
    const conditions = [];
    const params = [];
    if (building) {
      conditions.push('r.building = ?');
      params.push(building);
    }
    if (capacity) {
      conditions.push('r.capacity >= ?');
      params.push(capacity);
    }
    const query = `SELECT c.* FROM claim c JOIN room r ON c.building = r.building AND c.room = r.code` + (conditions.length > 0 ? ' WHERE ' + conditions.join(' AND ') : '');
    const [rows] = await pool.promise().execute(query, params);
    const claimsMap = {};
    for (const claim of rows) {
      claimsMap[`${claim.building} ${claim.room}`] = claim;
    }
    for (const room of rooms) {
      const key = `${room.building} ${room.code}`;
      if (room.availability === "AVAILABLE" && claimsMap[key]) {
        room.availability = "CLAIMED";
        const claim = claimsMap[key];
        room.currentEvent = {
          "eventName": claim.reason,
          "occupier": (claim.user === user) ? "you" : "someone",
          "isCourse": 0
        };
        room.until = claim.until ? formatTime(claim.until).substring(0, 5) : null;
      }
    }
    return rooms;
  }
  catch (error) {
    console.error("DATABASE > Error fetching claims for rooms:", error);
    throw error;
  }
}
module.exports.getClaimsForRooms = getClaimsForRooms;
async function releaseRoom(user) {
  try {
    const [result] = await pool.promise().execute('SELECT * FROM claim WHERE user = ?', [user]);
    if (result.length === 0) {
      return null;
    }
    await pool.promise().execute('DELETE FROM claim WHERE user = ?', [user]);
    return result[0];
  }
  catch (error) {
    console.error("DATABASE > Error releasing room:", error);
    throw error;
  }
}
module.exports.releaseRoom = releaseRoom;
async function getLastUpdates() {
  try {
    const [rows] = await pool.promise().execute('SELECT * FROM lastUpdated');
    const object = {};
    for (const row of rows) {
      object[row.updateName] = new Date(row.lastUpdate).getTime();
    }
    return object;
  }
  catch (error) {
    console.error("DATABASE > Error fetching last updates:", error);
    throw error;
  }
}
module.exports.getLastUpdates = getLastUpdates;