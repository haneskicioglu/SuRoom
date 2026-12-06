const mysql = require('mysql2');
const fs = require('fs');
const path = require('path');
const fetch = require('node-fetch');
const configPath = path.join(__dirname, '../Backend/config.json');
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
  return response.json();
}
async function getRooms() {
  try {
    const rooms = await fetchSUIS("prod/sis_api.room_service.api_get_rooms");
    if (rooms.status == "0" || !Array.isArray(rooms)) throw new Error("Failed to fetch rooms from SUIS API");
    const [hardcodedRooms] = await pool.execute('SELECT * FROM hardcodedRoom');
    const [hardcodedBuildings] = await pool.execute('SELECT * FROM hardcodedBuilding');
    const uniqueBuildings = new Set();
    for (const room of rooms) {
      if (!uniqueBuildings.has(room.building_code)) {
        const hardcodedBuilding = hardcodedBuildings.find(hb => hb.building === room.building_code);
        if (hardcodedBuilding) {
          room.building_desc = hardcodedBuilding.name;
        }
        uniqueBuildings.add({building: room.building_code, name: room.building_desc});
      }
    }
    const [buildingRows] = await pool.execute('SELECT building, name FROM building');
    const buildingsToAdd = [];
    const buildingsToRemove = [];
    const budldingsToUpdate = [];
    for (const building of uniqueBuildings) {
      const existsInDB = buildingRows.some(b => b.building === building.building);
      if (!existsInDB) {
        buildingsToAdd.push(building);
      } else {
        const dbBuilding = buildingRows.find(b => b.building === building.building);
        if (dbBuilding.name !== building.name) {
          budldingsToUpdate.push(building);
        }
      }
    }
    for (const dbBuilding of buildingRows) {
      const existsInAPI = Array.from(uniqueBuildings).some(b => b.building === dbBuilding.building);
      if (!existsInAPI) {
        buildingsToRemove.push(dbBuilding);
      }
    }
    for (const room of rooms) {
      const hardcodedRoom = hardcodedRooms.find(hr => hr.building === room.building_code && hr.code === room.code);
      if (hardcodedRoom) {
        if (hardcodedRoom.description) room.description = hardcodedRoom.description;
        if (hardcodedRoom.aliases) room.aliases = hardcodedRoom.aliases;
        if (hardcodedRoom.attributes) room.attributes = hardcodedRoom.attributes;
      }
    }
    const [roomRows] = await pool.execute('SELECT building, code FROM room');
    const toAdd = [];
    const toRemove = [];
    const alreadyExisting = [];
    for (const room of rooms) {
      const key = `${room.building_code}|${room.code}`;
      const existsInDB = roomRows.some(r => r.building === room.building_code && r.code === room.code);
      if (!existsInDB) {
        toAdd.push(key);
      } else {
        alreadyExisting.push(key);
      }
    }
    for (const dbRoom of roomRows) {
      const key = `${dbRoom.building}|${dbRoom.code}`;
      const existsInAPI = rooms.some(r => r.building === dbRoom.building && r.code === dbRoom.code);
      if (!existsInAPI) {
        toRemove.push(key);
      }
    }
    const [roomDetails] = await pool.execute('SELECT * FROM room where building in (?) and code in (?)', [alreadyExisting.map(r => r.split('|')[0]), alreadyExisting.map(r => r.split('|')[1])]);
    const toUpdate = [];
    for (const room of roomDetails) {
      const remote = rooms.find(r => r.building_code === room.building && r.code === room.code);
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
        await connection.execute('INSERT INTO building (building, name) VALUES ?', [addValues]);
      }
      if (buildingsToRemove.length > 0) {
        const removeValues = buildingsToRemove.map(building => [building.building]);
        await connection.execute('DELETE FROM building WHERE building = ?', [removeValues]);
      }
      if (budldingsToUpdate.length > 0) {
        for (const building of budldingsToUpdate) {
          await connection.execute('UPDATE building SET name = ? WHERE building = ?', [building.name, building.building]);
        }
      }
      if (toAdd.length > 0) {
        const addValues = toAdd.map(key => {
          const [building, code] = key.split('|');
          const room = rooms.find(r => r.building_code === building && r.code === code);
          return [room.building_code, room.code, room.room_desc, room.category, room.capacity, room.efficiency, room.attributes ? room.attributes.join(',') : null];
        });
        await connection.execute('INSERT INTO room (building, code, description, category, capacity, efficiency, attributes) VALUES ?', [addValues]);
      }
      if (toRemove.length > 0) {
        const removeValues = toRemove.map(key => {
          const [building, code] = key.split('|');
          return [building, code];
        });
        await connection.execute('DELETE FROM room WHERE building = ? AND code = ?', [removeValues]);
      }
      if (toUpdate.length > 0) {
        for (const key of toUpdate) {
          const [building, code] = key.split('|');
          const room = rooms.find(r => r.building_code === building && r.code === code);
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
module.exports.getRooms = getRooms;