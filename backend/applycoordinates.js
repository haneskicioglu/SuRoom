const fs = require('fs');
const mysql = require('mysql2');
const path = require('path');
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
async function applyCoordinates() {
  const buildings = fs.readdirSync('./coordinates');
  function toUV(polygon, imgWidth, imgHeight) {
    const flatPoints = polygon;
    const uvPoints = [];
    for (let i = 0; i < flatPoints.length; i += 2) {
      const u = Number(flatPoints[i] / imgWidth);
      const v = Number(flatPoints[i + 1] / imgHeight);
      uvPoints.push([u, v]);
    }
    return uvPoints;
  }
  const levelMapping = { // Level of each building's ground floor relative to IC's ground floor
    "FASS": 1,
    "FENS": 2,
    "FMAN": 2,
    "SL": 1,
    "SUSAM": 1,
    "UC": 3
  }
  const cornerCoordinates = {
    "FASS": [[40.890577, 29.377648], [40.890760, 29.378487], [40.889945, 29.377888], [40.890128, 29.378727]],
    "FENS": [[40.890818, 29.378743], [40.891003, 29.379569], [40.890144, 29.379007], [40.890329, 29.379833]],
    "FMAN": [[40.892252, 29.378170], [40.892454, 29.379074], [40.891545, 29.378445], [40.891747, 29.379350]],
    "SL": [[40.891858, 29.377128], [40.892043, 29.377951], [40.891483, 29.377276], [40.891668, 29.378099]],
    "SUSAM": [[40.889873, 29.377999], [40.889978, 29.378483], [40.889648, 29.378084], [40.889753, 29.378568]],
    "UC": [[40.891934, 29.379205], [40.892120, 29.380024], [40.890692, 29.379699], [40.890878, 29.380518]]
  }
  for (const building of buildings) {
    const buildingName = building.split('.')[0];
    const coords = JSON.parse(fs.readFileSync(`./coordinates/${building}`, 'utf8'));
    const presentRooms = {};
    for (let i = 0; i < coords.annotations.length; i++) {
      coords.annotations[i].building = buildingName;
      coords.annotations[i].room = coords.categories.find(cat => cat.id === coords.annotations[i].category_id)?.name || null;
      delete coords.annotations[i].category_id;
      coords.annotations[i].image = coords.images.find(img => img.id === coords.annotations[i].image_id) || null;
      coords.annotations[i].floor = coords.annotations[i].image ? coords.annotations[i].image.file_name.substring(coords.annotations[i].image.file_name.length - 5, coords.annotations[i].image.file_name.length - 4) : null;
      if (coords.annotations[i].floor === "G") coords.annotations[i].floor = "0";
      else if (coords.annotations[i].floor === "L") coords.annotations[i].floor = "-1";
      coords.annotations[i].floor = parseInt(coords.annotations[i].floor);
      delete coords.annotations[i].image_id;
      coords.annotations[i].floorWidth = coords.annotations[i].image ? coords.annotations[i].image.width : null;
      coords.annotations[i].floorHeight = coords.annotations[i].image ? coords.annotations[i].image.height : null;
      delete coords.annotations[i].image;
      coords.annotations[i].uv = toUV(coords.annotations[i].segmentation[0], coords.annotations[i].floorWidth, coords.annotations[i].floorHeight);
      delete coords.annotations[i].segmentation;
      delete coords.annotations[i].floorWidth;
      delete coords.annotations[i].floorHeight;
      delete coords.annotations[i].id;
      delete coords.annotations[i].iscrowd;
      delete coords.annotations[i].area;
      delete coords.annotations[i].bbox;
    }
    for (let i = 0; i < coords.annotations.length; i++) {
      const key = `${coords.annotations[i].room}`;
      if (!presentRooms[key]) {
        presentRooms[key] = {
          uv: coords.annotations[i].uv,
          floors: [coords.annotations[i].floor]
        };
      }
      else {
        presentRooms[key].floors.push(coords.annotations[i].floor);
      }
    }
    for (const room in presentRooms) {
      const result = await pool.promise().execute(`UPDATE room SET location = ? WHERE building = ? AND code = ?`, [JSON.stringify(presentRooms[room]), buildingName, room]);
      if (result[0].affectedRows === 0) {
        console.warn(`Room ${room} in building ${buildingName} not found in database.`);
      }
    }
    console.log(`Applying coordinates for building: ${buildingName}`);
    const result = await pool.promise().execute(`UPDATE building SET location = ? WHERE building = ?`, [JSON.stringify({
      level: levelMapping[buildingName] || 0,
      existingFloors: coords.images.map(img => {
        let floor = img.file_name.substring(img.file_name.length - 5, img.file_name.length - 4);
        if (floor === "G") floor = "0";
        else if (floor === "L") floor = "-1";
        return parseInt(floor);
      }),
      corners: cornerCoordinates[buildingName] || []
    }), buildingName]);
    if (result[0].affectedRows === 0) {
      console.warn(`Building ${buildingName} not found in database.`);
    }
  }
}
applyCoordinates().then(() => {
  console.log('Coordinates applied successfully.');
  pool.end();
}).catch(err => {
  console.error('Error applying coordinates:', err);
  pool.end();
});