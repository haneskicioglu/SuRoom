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
    "FMAN": [[40.892276, 29.378154], [40.892465, 29.379063], [40.891580, 29.378438], [40.891775, 29.379349]],
    "SL": [[40.891890, 29.377112], [40.892074, 29.377943], [40.891514, 29.377264], [40.891691, 29.378093]],
    "FASS": [[40.890609, 29.377624], [40.890786, 29.378458], [40.889974, 29.377880], [40.890151, 29.378713]],
    "FENS": [[40.890858, 29.378730], [40.891041, 29.379561], [40.890191, 29.378998], [40.890365, 29.379835]],
    "SUSAM": [[40.889909, 29.377983], [40.890008, 29.378468], [40.889680, 29.378074], [40.889783, 29.378560]],
    "UC": [[40.891963, 29.379196], [40.892139, 29.380006], [40.890727, 29.379688], [40.890905, 29.380512]],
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