const mysql = require('mysql2');
const fs = require('fs');
const path = require('path');
const fetch = require('node-fetch');
const configPath = path.join(__dirname, './config.json');
const config = JSON.parse(fs.readFileSync(configPath, 'utf-8'));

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
async function fetchSUIS(endpoint) {
  const response = await fetch(`https://suis.sabanciuniv.edu/${endpoint}`, {
    method: "GET",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Basic ${Buffer.from(`${config.suis.user}:${config.suis.pass}`).toString("base64")}`
    }
  });
  const bytes = Buffer.from(await response.arrayBuffer());
  const text = new TextDecoder('utf-8', { fatal: true }).decode(bytes);;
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
    }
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
        if (room.description !== remote.room_desc || room.category !== remote.category || room.capacity !== remote.capacity || room.efficiency !== remote.efficiency || JSON.stringify(localAttributes.sort()) !== JSON.stringify(remoteAttributes.sort())) {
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
            "https://w6.sabanciuniv.edu/fens/virtual-tours/" + room.building_code.toLowerCase() + "/" + room.room_code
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
          await connection.execute(`UPDATE room SET ${updatedFields.join(', ')} WHERE building = ? AND code = ?`, [...updatedValues, building, code]);
        }
      }
      if (buildingsToRemove.length > 0) {
        const removeValues = buildingsToRemove.map(building => building.building);
        await connection.execute('DELETE FROM building WHERE ' + removeValues.map(() => 'building = ?').join(' OR '), removeValues);
      }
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
async function fetchEvents() {
  try {
    const normalizeDate = value => String(value).slice(0, 10);

    const normalizeTime = value => {
      const [h, m, s = "00"] = String(value).trim().split(":");
      return `${h.padStart(2, "0")}:${m.padStart(2, "0")}:${s.slice(0, 2).padStart(2, "0")}`;
    };

    const makeKey = ({ id, building, roomcode, startRepeat, startTime }) => `${id}|${building}|${roomcode}|${normalizeDate(startRepeat)}|${normalizeTime(startTime)}`;

    const [rooms] = await pool.promise().execute('SELECT building, code FROM room');
    const [existingEvents] = await pool.promise().execute("SELECT id, building, roomcode, DATE_FORMAT(startRepeat, '%Y-%m-%d') AS startRepeat, TIME_FORMAT(startTime, '%H:%i:%s') AS startTime FROM event;");
    const remainingExisting = new Set(existingEvents.map(makeKey));
    const seenApiKeys = new Set();
    const eventsToAdd = [];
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
        });
        if (seenApiKeys.has(key)) continue;
        seenApiKeys.add(key);
        if (remainingExisting.delete(key)) continue;
        if (!existingEventKeys.has(eventKey)) {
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
              event.contact_name = "Unknown Instructor";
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
            clubCode: null,
            clubEstimated: false
          };
          eventsToAdd.push(eventObj);
        }
      }
    }
    const eventsToRemove = [...remainingExisting].map(key => {
      const [id, building, roomcode, startRepeat, startTime] = key.split("|");
      return { id, building, roomcode, startRepeat, startTime };
    });
    for (const eventKey of existingEventKeys) {
      const [id, building, roomcode, startRepeat, startTime] = eventKey.split('|');
      eventsToRemove.push({ id, building, roomcode, startRepeat, startTime });
    }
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
      return { s: true, eventsAdded: eventsToAdd, eventsRemoved: eventsToRemove };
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
async function getAllRooms() {
  const [rows] = await pool.promise().execute('SELECT room.*, building.name AS building_name FROM room, building WHERE room.building = building.building');
  return rows;
}
module.exports.getAllRooms = getAllRooms;
async function getAllEvents() {
  const [rows] = await pool.promise().execute('SELECT * FROM event');
  return rows;
}
module.exports.getAllEvents = getAllEvents;
async function searchEvents(building, roomcode, startDate, endDate) {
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
      conditions.push(`(${dayConditions})`);
      params.push(...daysInRange);
    }
  }

  const [rows] = await pool.promise().execute(
    `SELECT * FROM event WHERE ${conditions.join(' AND ')}`,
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
    return r;
  });
}
module.exports.searchEvents = searchEvents;
async function searchRooms(building, capacity) {
  const conditions = [];
  const params = [];
  if (building && building.trim() !== "") {
    conditions.push('building = ?');
    params.push(building);
  }
  if (capacity && !isNaN(capacity)) {
    conditions.push('capacity >= ?');
    params.push(capacity);
  }
  const query = `SELECT * FROM room` + (conditions.length > 0 ? ' WHERE ' + conditions.join(' AND ') : '');
  const [rows] = await pool.promise().execute(query, params);
  return rows.map(r => {
    if (typeof r.attributes === "string") {
      const attributes = r.attributes.trim();
      r.attributes = attributes ? attributes.split(",").map(f => f.trim()) : [];
    } else if (r.attributes == null) {
      r.attributes = [];
    }
    return r;
  });
}
module.exports.searchRooms = searchRooms;
async function getRoom(building, code) {
  try {
    const [rows] = await pool.promise().execute('SELECT * FROM room WHERE building = ? AND code = ?', [building, code]);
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
    return room;
  }
  catch (error) {
    console.error("DATABASE > Error fetching room:", error);
    throw error;
  }
}
module.exports.getRoom = getRoom;
function getCurrentEvents(rooms, events) {
  const today = new Date();
  for (const event of events) {
    const startDate = new Date(event.startRepeat);
    const endDate = new Date(event.endRepeat);
    if (today >= startDate && today <= endDate) {
      const dayCode = ['U', 'M', 'T', 'W', 'R', 'F', 'S'][today.getDay()];
      if (event.repeatDays.includes(dayCode)) {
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
  }
  for (const event of events) {
    if (event.currentlyHappening === undefined) {
      event.currentlyHappening = false;
      event.until = null;
    }
  }
  for (const event of events) {
    for (let i = 0; i < rooms.length; i++) {
      if (rooms[i].building === event.building && rooms[i].code === event.roomcode) {
        rooms[i].availability = (event.currentlyHappening ? "RESERVED" : "AVAILABLE");
        rooms[i].currentEvent = event.currentlyHappening ? event : null;
        if (event.until) {
          if (rooms[i].until) {
            const roomUntilTime = (() => {
              const [hours, minutes] = rooms[i].until.split(':').map(x => parseInt(x));
              return hours * 60 + minutes;
            })();
            const eventUntilTime = (() => {
              const [hours, minutes] = event.until.split(':').map(x => parseInt(x));
              return hours * 60 + minutes;
            })();
            if (eventUntilTime < roomUntilTime) {
              rooms[i].until = event.until;
            }
          }
          else rooms[i].until = event.until;
        }
      }
    }
  }
  for (const room of rooms) {
    if (!room.hasOwnProperty('availability')) {
      room.availability = "AVAILABLE";
      room.currentEvent = null;
      room.until = null;
    }
  }
  return rooms;
}
module.exports.getCurrentEvents = getCurrentEvents;