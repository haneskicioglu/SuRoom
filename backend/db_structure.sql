CREATE DATABASE IF NOT EXISTS suroom_db;

USE suroom_db;

CREATE TABLE IF NOT EXISTS `room` (
	`building` VARCHAR(255) NOT NULL,
	`code` VARCHAR(255) NOT NULL,
	`description` TEXT(65535),
	`category` TEXT(65535),
	`efficiency` FLOAT,
	`capacity` INTEGER,
	`attributes` TEXT(65535),
	`location` JSON,
	`aliases` TEXT(65535),
	`tourURL` VARCHAR(255),
	PRIMARY KEY(`building`, `code`)
);


CREATE TABLE IF NOT EXISTS `building` (
	`building` VARCHAR(255) NOT NULL,
	`name` TEXT(65535),
	`location` JSON,
	PRIMARY KEY(`building`)
);


CREATE TABLE IF NOT EXISTS `event` (
	`id` VARCHAR(255) NOT NULL,
	`building` VARCHAR(255) NOT NULL,
	`roomcode` VARCHAR(255) NOT NULL,
	`isCourse` BOOLEAN NOT NULL DEFAULT FALSE,
	`isRepeat` BOOLEAN NOT NULL DEFAULT FALSE,
	`startRepeat` DATE,
	`endRepeat` DATE,
	`repeatDays` VARCHAR(255),
	`startTime` TIME NOT NULL,
	`endTime` TIME NOT NULL,
	`courseInfo` JSON,
	`eventName` TEXT(65535) NOT NULL,
	`occupier` TEXT(65535) NOT NULL,
	`additionalInfo` JSON,
	`clubCode` VARCHAR(255),
	`clubEstimated` BOOLEAN
);


CREATE TABLE IF NOT EXISTS `claim` (
	`user` VARCHAR(255) NOT NULL,
	`building` VARCHAR(255) NOT NULL,
	`room` VARCHAR(255) NOT NULL,
	`until` TIMESTAMP,
	`reason` TEXT(65535),
	`start` TIMESTAMP,
	`lastConfirmed` TIMESTAMP,
	PRIMARY KEY(`user`)
);


CREATE TABLE IF NOT EXISTS `clubs` (
	`code` VARCHAR(255),
	`url` VARCHAR(255) NOT NULL,
	`name` VARCHAR(255) NOT NULL,
	`logoURL` VARCHAR(255),
	`hideCode` BOOLEAN NOT NULL DEFAULT FALSE,
	PRIMARY KEY(`url`)
);


CREATE TABLE IF NOT EXISTS `user` (
	`email` VARCHAR(255) NOT NULL,
	`name` VARCHAR(255) NOT NULL,
	`preferredClub` VARCHAR(255),
	`settings` JSON,
	PRIMARY KEY(`email`)
);


CREATE TABLE IF NOT EXISTS `club_memberships` (
	`club` VARCHAR(255) NOT NULL,
	`email` VARCHAR(255) NOT NULL,
	`isHardcoded` BOOLEAN,
	PRIMARY KEY(`club`, `email`)
);


CREATE TABLE IF NOT EXISTS `hardcodedBuilding` (
	`id` VARCHAR(255) NOT NULL,
	`name` VARCHAR(255) NOT NULL,
	PRIMARY KEY(`id`)
);


CREATE TABLE IF NOT EXISTS `hardcodedRoom` (
	`building` VARCHAR(255) NOT NULL,
	`code` VARCHAR(255) NOT NULL,
	`description` VARCHAR(255),
	`attributes` TEXT(65535),
	`aliases` TEXT(65535),
	PRIMARY KEY(`building`, `code`)
);


CREATE TABLE IF NOT EXISTS `hardcodedClub` (
	`url` VARCHAR(255) NOT NULL,
	`code` VARCHAR(255),
	`name` VARCHAR(255),
	`logoURL` VARCHAR(255),
	`hideCode` BOOLEAN NOT NULL DEFAULT FALSE,
	PRIMARY KEY(`url`)
);


CREATE TABLE IF NOT EXISTS `session` (
	`token` VARCHAR(128) NOT NULL,
	`user` VARCHAR(255) NOT NULL,
	`lastContact` TIMESTAMP NOT NULL,
	PRIMARY KEY(`token`)
);

CREATE TABLE fcm (
  token VARCHAR(255) PRIMARY KEY,
  email VARCHAR(255) NOT NULL,
  platform VARCHAR(20),
  updatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (email) REFERENCES user(email) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS fcmlive (
  token VARCHAR(255) NOT NULL PRIMARY KEY,
  email VARCHAR(255) NOT NULL,
  type VARCHAR(16) NOT NULL,
  activityId VARCHAR(128) NULL,
  updatedAt TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS `lastUpdated` (
	`updateName` VARCHAR(255) NOT NULL,
	`lastUpdate` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
	PRIMARY KEY(`updateName`)
);

ALTER TABLE `room`
ADD CONSTRAINT `fk_room_building`
FOREIGN KEY (`building`) REFERENCES `building` (`building`)
ON UPDATE CASCADE ON DELETE NO ACTION;

ALTER TABLE `event`
ADD CONSTRAINT `fk_event_room`
FOREIGN KEY (`building`, `roomcode`)
REFERENCES `room` (`building`, `code`)
ON UPDATE CASCADE ON DELETE CASCADE,
ADD CONSTRAINT `fk_event_club`
FOREIGN KEY (`clubCode`) REFERENCES `clubs` (`url`)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE `claim`
ADD CONSTRAINT `fk_claim_room`
FOREIGN KEY (`building`, `room`)
REFERENCES `room` (`building`, `code`)
ON UPDATE CASCADE ON DELETE CASCADE,
ADD CONSTRAINT `fk_claim_user`
FOREIGN KEY (`user`) REFERENCES `user` (`email`)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE `club_memberships`
ADD CONSTRAINT `fk_membership_club`
FOREIGN KEY (`club`) REFERENCES `clubs` (`url`)
ON UPDATE CASCADE ON DELETE CASCADE,
ADD CONSTRAINT `fk_membership_user`
FOREIGN KEY (`email`) REFERENCES `user` (`email`)
ON UPDATE CASCADE ON DELETE CASCADE;

ALTER TABLE `user`
ADD CONSTRAINT `fk_user_preferred_club`
FOREIGN KEY (`preferredClub`) REFERENCES `clubs` (`url`)
ON UPDATE CASCADE ON DELETE SET NULL;

ALTER TABLE `hardcodedBuilding`
ADD CONSTRAINT `fk_hardcoded_building`
FOREIGN KEY (`id`) REFERENCES `building` (`building`)
ON UPDATE CASCADE ON DELETE NO ACTION;

ALTER TABLE `hardcodedRoom`
ADD CONSTRAINT `fk_hardcoded_room`
FOREIGN KEY (`building`, `code`)
REFERENCES `room` (`building`, `code`)
ON UPDATE CASCADE ON DELETE NO ACTION;

ALTER TABLE `hardcodedClub`
ADD CONSTRAINT `fk_hardcoded_club`
FOREIGN KEY (`url`) REFERENCES `clubs` (`url`)
ON UPDATE CASCADE ON DELETE NO ACTION;

ALTER TABLE `session`
ADD CONSTRAINT `fk_session_user`
FOREIGN KEY (`user`) REFERENCES `user` (`email`)
ON UPDATE CASCADE ON DELETE CASCADE;


INSERT INTO `hardcodedClub` (`url`, `code`, `name`, `logoURL`, `hideCode`) VALUES
('/en/clubs/economics-and-management-club', 'EİK', NULL, NULL, FALSE),
('/en/clubs/game-development-club', 'SUOG', NULL, NULL, FALSE),
('/en/clubs/horseback-riding-club', 'SUHORSE', NULL, NULL, FALSE),
('/en/clubs/kai-airtificial-intelligence-and-machine-learning-club', 'kAi', 'Artificial Intelligence and Machine Learning Club', NULL, FALSE),
('/en/clubs/motor-racing-club', 'SUMRC', NULL, NULL, FALSE),
('/en/clubs/music-club', 'MÜZİKUS', NULL, NULL, FALSE),
('/en/clubs/quality-and-efficiency-club', 'KAVEK', NULL, NULL, FALSE),
('/en/node/55', 'SUMünazara', NULL, NULL, FALSE),
('/en/node/59', 'TTWC', NULL, NULL, FALSE),
('/en/node/65', 'SUDOSK', NULL, NULL, FALSE),
('/en/node/89', 'GGK', NULL, NULL, FALSE),
('/en/clubs/sabanci-university-effective-altruism-ea', NULL, 'Effective Altruism', NULL, FALSE),
('/en/clubs/sabanci-university-rocket-club-suroc', NULL, 'Rocket Club', NULL, FALSE),
('/en/clubs/sabanci-university-rover-club-surover', NULL, 'Rover Club', NULL, FALSE),
('/en/clubs/sabanci-university-running-club-kosu', NULL, 'Running Club', NULL, FALSE);


-- Setting preferred clubs for users based on their email addresses
UPDATE user SET preferredClub = "/en/node/58" WHERE email = "cinar.yetisen@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/node/61" WHERE email = "cihangir.gundogdu@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/node/59" WHERE email = "sevval.aydin@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/node/65" WHERE email = "yusuf.gun@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/bridge-universal-humanities-club-subuh" WHERE email = "ahmet.kurt@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/offtown-festival" WHERE email = "gizem.altay@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/astronomy-society-astrosu" WHERE email = "efdal.yilmaz@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/bridge-universal-humanities-club-subuh" WHERE email = "omer.eliuz@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/music-club" WHERE email = "can.buldan@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/dance-club-sudance" WHERE email = "duru.cil@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/node/58" WHERE email = "cinar.yetisen@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/node/61" WHERE email = "cihangir.gundogdu@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/node/59" WHERE email = "sevval.aydin@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/node/65" WHERE email = "yusuf.gun@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/bridge-universal-humanities-club-subuh" WHERE email = "ahmet.kurt@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/offtown-festival" WHERE email = "gizem.altay@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/astronomy-society-astrosu" WHERE email = "efdal.yilmaz@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/bridge-universal-humanities-club-subuh" WHERE email = "omer.eliuz@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/music-club" WHERE email = "can.buldan@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/dance-club-sudance" WHERE email = "duru.cil@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/ieee-student-branch" WHERE email = "ege.sagiroglu@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/horseback-riding-club" WHERE email = "eray.cikmaz@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/radio-club-radyosu" WHERE email = "sarp.bicakci@sabanciuniv.edu";
UPDATE user SET preferredClub = "/en/clubs/sabanci-university-effective-altruism-ea" WHERE email = "burkay.alidagi@sabanciuniv.edu";

GRANT ALL PRIVILEGES ON suroom_db.* TO 'server'@'localhost';
FLUSH PRIVILEGES;