const fs = require('fs');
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
    coords.annotations[i].level = coords.annotations[i].floor + levelMapping[buildingName];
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
  fs.writeFileSync(`./coordinates-processed/${buildingName}.json`, JSON.stringify(presentRooms, null, 2));
}