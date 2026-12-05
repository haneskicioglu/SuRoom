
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